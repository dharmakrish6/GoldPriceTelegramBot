import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/dates.dart';
import '../core/messages.dart';
import '../core/models.dart';

/// All app data, persisted as JSON in shared preferences.
class AppStore extends ChangeNotifier {
  static const _key = 'wishpal_state_v1';

  final List<Person> persons = [];
  final List<Occasion> occasions = [];
  final List<WishLog> wishes = [];
  final List<WishTemplate> customTemplates = [];
  AppSettings settings = AppSettings();

  /// Called (debounced) after every change, e.g. to reschedule notifications.
  void Function(AppStore store)? onDataChanged;
  Timer? _debounce;

  static Future<AppStore> load() async {
    final store = AppStore();
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw != null) {
      try {
        store._fromJson(jsonDecode(raw) as Map<String, dynamic>);
      } catch (e) {
        debugPrint('WishPal: could not read saved data: $e');
      }
    }
    return store;
  }

  void _fromJson(Map<String, dynamic> j) {
    List<Map<String, dynamic>> list(String k) =>
        ((j[k] as List?) ?? const []).cast<Map<String, dynamic>>();
    persons
      ..clear()
      ..addAll(list('persons').map(Person.fromJson));
    occasions
      ..clear()
      ..addAll(list('occasions').map(Occasion.fromJson));
    wishes
      ..clear()
      ..addAll(list('wishes').map(WishLog.fromJson));
    customTemplates
      ..clear()
      ..addAll(list('templates').map(WishTemplate.fromJson));
    settings = AppSettings.fromJson((j['settings'] as Map?)?.cast<String, dynamic>() ?? const {});
  }

  Map<String, dynamic> toJson() => {
        'version': 1,
        'persons': persons.map((e) => e.toJson()).toList(),
        'occasions': occasions.map((e) => e.toJson()).toList(),
        'wishes': wishes.map((e) => e.toJson()).toList(),
        'templates': customTemplates.map((e) => e.toJson()).toList(),
        'settings': settings.toJson(),
      };

  Future<void> save() async {
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, jsonEncode(toJson()));
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 800), () => onDataChanged?.call(this));
  }

  String exportBackup() => const JsonEncoder.withIndent('  ').convert(toJson());

  Future<void> restoreBackup(String json) async {
    final data = jsonDecode(json) as Map<String, dynamic>;
    if (data['persons'] is! List || data['occasions'] is! List) {
      throw const FormatException('Not a WishPal backup file');
    }
    _fromJson(data);
    await save();
  }

  Future<void> clearAll() async {
    persons.clear();
    occasions.clear();
    wishes.clear();
    await save();
  }

  // ---------- Lookups ----------

  Person? personById(String? id) {
    if (id == null) return null;
    for (final p in persons) {
      if (p.id == id) return p;
    }
    return null;
  }

  Occasion? occasionById(String? id) {
    if (id == null) return null;
    for (final o in occasions) {
      if (o.id == id) return o;
    }
    return null;
  }

  List<Occasion> occasionsFor(String personId) =>
      occasions.where((o) => o.personId == personId).toList();

  Occasion? occasionOfType(String personId, OccasionType type) {
    for (final o in occasions) {
      if (o.personId == personId && o.type == type) return o;
    }
    return null;
  }

  Person? findPersonByName(String name) {
    final n = name.trim().toLowerCase();
    if (n.isEmpty) return null;
    for (final p in persons) {
      if (p.name.trim().toLowerCase() == n) return p;
    }
    return null;
  }

  String labelFor(Occasion o) {
    final p = personById(o.personId);
    final name = p?.name ?? (o.title.isNotEmpty ? o.title : 'Someone');
    return switch (o.type) {
      OccasionType.birthday => "$name's Birthday",
      OccasionType.anniversary => "$name's Anniversary",
      OccasionType.other => o.title.isNotEmpty ? o.title : 'Reminder',
    };
  }

  /// Whether a wish was logged for this occasion on (or up to 2 days before) its date.
  bool wishedFor(Occasion o, DateTime occurrenceDate) {
    final d = dateOnly(occurrenceDate);
    return wishes.any((w) =>
        w.occasionId == o.id &&
        !dateOnly(w.at).isAfter(d.add(const Duration(days: 2))) &&
        !dateOnly(w.at).isBefore(d.subtract(const Duration(days: 3))));
  }

  List<WishLog> wishesFor(String personId) =>
      wishes.where((w) => w.personId == personId).toList()..sort((a, b) => b.at.compareTo(a.at));

  // ---------- Mutations ----------

  Future<void> upsertPerson(Person p) async {
    final i = persons.indexWhere((x) => x.id == p.id);
    if (i >= 0) {
      persons[i] = p;
    } else {
      persons.add(p);
    }
    await save();
  }

  Future<void> deletePerson(String id) async {
    persons.removeWhere((p) => p.id == id);
    occasions.removeWhere((o) => o.personId == id);
    await save();
  }

  Future<void> upsertOccasion(Occasion o) async {
    final i = occasions.indexWhere((x) => x.id == o.id);
    if (i >= 0) {
      occasions[i] = o;
    } else {
      occasions.add(o);
    }
    await save();
  }

  Future<void> deleteOccasion(String id) async {
    occasions.removeWhere((o) => o.id == id);
    await save();
  }

  /// Sets (or clears, when [date] is null) a person's birthday or anniversary.
  void setPersonDate(Person p, OccasionType type, ({int? year, int month, int day})? date) {
    final existing = occasionOfType(p.id, type);
    if (date == null) {
      if (existing != null) occasions.remove(existing);
      return;
    }
    if (existing != null) {
      existing
        ..month = date.month
        ..day = date.day
        ..year = date.year;
    } else {
      occasions.add(Occasion(personId: p.id, type: type, month: date.month, day: date.day, year: date.year));
    }
  }

  Future<void> logWish({Occasion? occasion, Person? person, required String label, String message = ''}) async {
    wishes.add(WishLog(
      occasionId: occasion?.id,
      personId: person?.id ?? occasion?.personId,
      at: DateTime.now(),
      label: label,
      message: message,
    ));
    await save();
  }

  Future<void> addCustomTemplate(WishTemplate t) async {
    customTemplates.add(t);
    await save();
  }

  Future<void> removeCustomTemplate(String id) async {
    customTemplates.removeWhere((t) => t.id == id);
    await save();
  }

  // ---------- Import helpers (call save() once afterwards) ----------

  /// Finds a person by device id or name, or creates one. Fills in a missing phone.
  Person ensurePerson(String name, {String phone = '', String? deviceContactId}) {
    Person? p;
    if (deviceContactId != null) {
      p = persons.where((x) => x.deviceContactId == deviceContactId).firstOrNull;
    }
    p ??= findPersonByName(name);
    if (p == null) {
      p = Person(name: name.trim(), phone: phone, deviceContactId: deviceContactId);
      persons.add(p);
    } else {
      if (p.phone.isEmpty && phone.isNotEmpty) p.phone = phone;
      p.deviceContactId ??= deviceContactId;
    }
    return p;
  }

  /// Adds an occasion unless an equivalent one exists. Returns true if added.
  bool addOccasionIfNew(Occasion o) {
    final dup = occasions.any((x) =>
        (o.externalId != null && x.externalId == o.externalId) ||
        (x.type == o.type &&
            x.month == o.month &&
            x.day == o.day &&
            (o.personId != null
                ? x.personId == o.personId
                : x.title.toLowerCase() == o.title.toLowerCase())));
    if (dup) return false;
    occasions.add(o);
    return true;
  }

  // ---------- Messages ----------

  List<WishTemplate> get allTemplates => [...customTemplates, ...builtinTemplates];

  Map<String, String?> contextFor(Occasion? o, Person? p, {DateTime? on}) {
    final date = on ?? (o != null ? (nextOccurrence(o, DateTime.now()) ?? DateTime.now()) : DateTime.now());
    final years = o != null ? yearsOn(o, date) : null;
    final name = p?.name ?? '';
    return {
      'name': name,
      'first': firstName(name),
      'age': years?.toString(),
      'ordinal': years != null ? ordinal(years) : null,
      'title': o == null ? null : (o.title.isNotEmpty ? o.title : o.type.label.toLowerCase()),
      'sender': settings.senderName.isEmpty ? null : settings.senderName,
    };
  }

  /// Templates matching the occasion type and filters whose placeholders can be filled.
  List<WishTemplate> templatesFor(OccasionType? type, Map<String, String?> ctx, {String? lang, String? tone}) {
    return allTemplates.where((t) {
      final typeOk = t.type == 'any' || type == null || t.type == type.name;
      final langOk = lang == null || t.lang == lang;
      final toneOk = tone == null || tone == 'any' || t.tone == tone;
      return typeOk && langOk && toneOk && templateUsable(t.text, ctx);
    }).toList();
  }

  final _rng = Random();

  /// Picks a suitable message, preferring the user's language and tone.
  String suggestMessage(Occasion? o, Person? p, {String? lang, String? tone, DateTime? on}) {
    final ctx = contextFor(o, p, on: on);
    var list = templatesFor(o?.type, ctx, lang: lang ?? settings.lang, tone: tone ?? settings.tone);
    if (list.isEmpty) list = templatesFor(o?.type, ctx, lang: lang ?? settings.lang);
    if (list.isEmpty) list = templatesFor(o?.type, ctx);
    final specific = list.where((t) => t.type != 'any').toList();
    final pool = specific.isNotEmpty ? specific : list;
    if (pool.isEmpty) return 'Hi ${ctx['first']}! 🎉';
    return withSignature(fillTemplate(pool[_rng.nextInt(pool.length)].text, ctx));
  }

  String withSignature(String msg) {
    if (!settings.appendSignature || settings.senderName.trim().isEmpty) return msg;
    if (msg.contains(settings.senderName)) return msg;
    return '$msg\n\n— ${settings.senderName.trim()}';
  }
}
