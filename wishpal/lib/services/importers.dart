import 'package:device_calendar_plus/device_calendar_plus.dart' as dc;
import 'package:file_picker/file_picker.dart';
import 'package:flutter_contacts/flutter_contacts.dart' as fc;

import '../core/models.dart';
import '../core/parsers.dart';
import '../data/store.dart';

/// One row in the import preview. `type == null` means "contact only".
class ImportCandidate {
  final String title;
  final String subtitle;
  final OccasionType? type;
  String personName;
  final String phone;
  final int month;
  final int day;
  int? year;
  final int? startYear; // ICS DTSTART year: maybe the birth year
  final bool recurring;
  final String? externalId;
  final String? deviceContactId;
  final String source;
  bool selected;

  ImportCandidate({
    required this.title,
    this.subtitle = '',
    required this.type,
    this.personName = '',
    this.phone = '',
    this.month = 1,
    this.day = 1,
    this.year,
    this.startYear,
    this.recurring = true,
    this.externalId,
    this.deviceContactId,
    required this.source,
    this.selected = true,
  });
}

class ImportException implements Exception {
  final String message;
  ImportException(this.message);
  @override
  String toString() => message;
}

class Importers {
  Importers._();

  // ---------- Phone calendar ----------

  static Future<List<dc.Calendar>> deviceCalendars() async {
    final plugin = dc.DeviceCalendar.instance;
    final status = await plugin.requestPermissions();
    if (status != dc.CalendarPermissionStatus.granted) {
      throw ImportException('Calendar permission was not granted. Allow it in system settings to import events.');
    }
    final cals = await plugin.listCalendars();
    return cals.where((c) => !c.hidden).toList();
  }

  /// Reads the next 12 months of events from the chosen calendars. Each event
  /// (series) appears once, at its first occurrence.
  static Future<List<ImportCandidate>> fromDeviceCalendars(List<dc.Calendar> calendars) async {
    final now = DateTime.now();
    final start = DateTime(now.year, now.month, now.day);
    final end = DateTime(now.year + 1, now.month, now.day + 1);
    final events = await dc.DeviceCalendar.instance.listEvents(
      start,
      end,
      calendarIds: calendars.map((c) => c.id).toList(),
    );
    final calName = {for (final c in calendars) c.id: c.name};
    final seen = <String>{};
    final out = <ImportCandidate>[];
    events.sort((a, b) => a.startDate.compareTo(b.startDate));
    for (final e in events) {
      if (!seen.add(e.eventId)) continue;
      final cal = calName[e.calendarId] ?? '';
      final isBirthdayCalendar = RegExp('birthday|contacts', caseSensitive: false).hasMatch(cal);
      var type = classify(e.title);
      if (type == OccasionType.other && isBirthdayCalendar) type = OccasionType.birthday;
      final yearly = e.recurrenceRule is dc.YearlyRecurrence || isBirthdayCalendar;
      final repeatsOtherwise = e.isRecurring && !yearly;
      final d = e.startDate; // local; all-day events are floating dates
      out.add(ImportCandidate(
        title: e.title.isEmpty ? '(untitled)' : e.title,
        subtitle: [cal, if (repeatsOtherwise) 'repeats (not yearly)'].where((s) => s.isNotEmpty).join(' · '),
        type: type,
        personName: type == OccasionType.other ? '' : extractName(e.title),
        month: d.month,
        day: d.day,
        year: yearly ? null : d.year,
        recurring: yearly,
        externalId: 'cal:${e.eventId}',
        source: 'calendar',
        // Birthdays/anniversaries and yearly events are pre-selected; weekly
        // meetings etc. are shown but not selected.
        selected: type != OccasionType.other || (yearly && !repeatsOtherwise),
      ));
    }
    return out;
  }

  // ---------- Phone contacts ----------

  static Future<List<ImportCandidate>> fromDeviceContacts() async {
    final status = await fc.FlutterContacts.permissions.request(fc.PermissionType.read);
    if (status != fc.PermissionStatus.granted && status != fc.PermissionStatus.limited) {
      throw ImportException('Contacts permission was not granted. Allow it in system settings to import contacts.');
    }
    final contacts = await fc.FlutterContacts.getAll(
      properties: {fc.ContactProperty.name, fc.ContactProperty.phone, fc.ContactProperty.event},
    );
    final out = <ImportCandidate>[];
    for (final c in contacts) {
      final name = (c.displayName ?? '').trim();
      if (name.isEmpty) continue;
      final phone = c.phones.isNotEmpty ? c.phones.first.number : '';
      var hasDate = false;
      for (final ev in c.events) {
        final type = switch (ev.label.label) {
          fc.EventLabel.birthday => OccasionType.birthday,
          fc.EventLabel.anniversary => OccasionType.anniversary,
          _ => null,
        };
        if (type == null) continue;
        hasDate = true;
        final year = ev.year != null && ev.year! >= 1900 ? ev.year : null;
        out.add(ImportCandidate(
          title: '$name · ${type.label}',
          subtitle: phone,
          type: type,
          personName: name,
          phone: phone,
          month: ev.month,
          day: ev.day,
          year: year,
          deviceContactId: c.id,
          source: 'contacts',
        ));
      }
      if (!hasDate && phone.isNotEmpty) {
        out.add(ImportCandidate(
          title: name,
          subtitle: '$phone · no birthday saved',
          type: null,
          personName: name,
          phone: phone,
          deviceContactId: c.id,
          source: 'contacts',
          selected: false,
        ));
      }
    }
    out.sort((a, b) => (a.type == null ? 1 : 0) - (b.type == null ? 1 : 0));
    return out;
  }

  // ---------- Files ----------

  /// Lets the user pick a .ics or .vcf file and parses it.
  static Future<List<ImportCandidate>?> fromFile() async {
    final files = await FilePicker.pickFiles(type: FileType.any);
    if (files.isEmpty) return null;
    final text = await files.first.xFile.readAsString();
    return parseFileText(text);
  }

  static List<ImportCandidate> parseFileText(String text) {
    final upper = text.toUpperCase();
    if (upper.contains('BEGIN:VCALENDAR') || upper.contains('BEGIN:VEVENT')) {
      final now = DateTime.now();
      return parseICS(text).map((e) {
        final past = !e.yearly && DateTime(e.date.year ?? now.year, e.date.month, e.date.day).isBefore(DateTime(now.year, now.month, now.day));
        return ImportCandidate(
          title: e.summary,
          subtitle: [if (e.freq != null && !e.yearly) 'repeats ${e.freq!.toLowerCase()}', if (past) 'in the past']
              .join(' · '),
          type: e.type,
          personName: e.name,
          month: e.date.month,
          day: e.date.day,
          year: e.yearly ? null : e.date.year,
          startYear: e.yearly ? e.date.year : null,
          recurring: e.yearly,
          externalId: e.uid != null ? 'ics:${e.uid}' : null,
          source: 'file',
          selected: (e.type != OccasionType.other || e.yearly) && !past,
        );
      }).toList();
    }
    if (upper.contains('BEGIN:VCARD')) {
      final out = <ImportCandidate>[];
      for (final v in parseVCF(text)) {
        void add(OccasionType t, DateParts d) => out.add(ImportCandidate(
              title: '${v.name} · ${t.label}',
              subtitle: v.phone,
              type: t,
              personName: v.name,
              phone: v.phone,
              month: d.month,
              day: d.day,
              year: d.year,
              source: 'file',
            ));
        if (v.birthday != null) add(OccasionType.birthday, v.birthday!);
        if (v.anniversary != null) add(OccasionType.anniversary, v.anniversary!);
        if (v.birthday == null && v.anniversary == null && v.phone.isNotEmpty) {
          out.add(ImportCandidate(
            title: v.name,
            subtitle: '${v.phone} · no birthday saved',
            type: null,
            personName: v.name,
            phone: v.phone,
            source: 'file',
            selected: false,
          ));
        }
      }
      return out;
    }
    throw ImportException('This file is not a calendar (.ics) or contacts (.vcf) file.');
  }

  /// Saves the selected candidates. Returns (people added/updated, occasions added).
  static Future<(int, int)> commit(AppStore store, List<ImportCandidate> items, {bool useStartYear = false}) async {
    final before = store.persons.length;
    var added = 0;
    for (final c in items.where((c) => c.selected)) {
      Person? person;
      if (c.personName.trim().isNotEmpty && c.type != OccasionType.other) {
        person = store.ensurePerson(c.personName, phone: c.phone, deviceContactId: c.deviceContactId);
      }
      if (c.type == null) continue;
      final ok = store.addOccasionIfNew(Occasion(
        personId: person?.id,
        type: c.type!,
        title: c.type == OccasionType.other ? c.title : '',
        month: c.month,
        day: c.day,
        year: c.year ?? (useStartYear && c.type != OccasionType.other ? c.startYear : null),
        recurring: c.recurring,
        source: c.source,
        externalId: c.externalId,
      ));
      if (ok) added++;
    }
    await store.save();
    return (store.persons.length - before, added);
  }
}
