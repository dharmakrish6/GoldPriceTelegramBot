// Parsers for iCalendar (.ics) and vCard (.vcf) files, plus helpers that work
// out whether a calendar entry is a birthday / anniversary and whose it is.

import 'models.dart';

class DateParts {
  final int? year;
  final int month;
  final int day;
  const DateParts(this.year, this.month, this.day);
  @override
  String toString() => '${year ?? '----'}-$month-$day';
}

OccasionType classify(String? summary) {
  final s = summary ?? '';
  if (RegExp(r"\b(birthday|bday|b['’-]?day)\b|जन्मदिन|பிறந்தநாள்|பிறந்த நாள்", caseSensitive: false).hasMatch(s)) {
    return OccasionType.birthday;
  }
  if (RegExp(r'anniversary|सालगिरह|திருமண நாள்', caseSensitive: false).hasMatch(s)) {
    return OccasionType.anniversary;
  }
  return OccasionType.other;
}

/// "Asha's Birthday 🎂" -> "Asha", "Birthday of Ravi" -> "Ravi".
String extractName(String? summary) {
  var s = summary ?? '';
  s = s.replaceAll(RegExp(r'[\u{1F300}-\u{1FAFF}\u{2600}-\u{27BF}\u{FE0F}]', unicode: true), '');
  s = s.replaceAll(RegExp(r'\b(happy|wedding)\b', caseSensitive: false), '');
  s = s.replaceAll(RegExp(r"(['’]s)?\s*\b(birthday|bday|b['’-]?day|anniversary)\b", caseSensitive: false), '');
  s = s.replaceAll(RegExp(r'^[\s:\-–—,]*(of|for)\b', caseSensitive: false), '');
  s = s.replaceAll(RegExp(r'^[\s:\-–—,!]+|[\s:\-–—,!]+$'), '');
  s = s.replaceAll(RegExp(r'\s{2,}'), ' ');
  return s.trim();
}

String unfold(String text) =>
    text.replaceAll(RegExp(r'\r\n?'), '\n').replaceAll(RegExp(r'\n[ \t]'), '');

class _Line {
  final String name;
  final Map<String, String> params;
  final String value;
  _Line(this.name, this.params, this.value);
}

_Line? _parseLine(String line) {
  var inQuote = false;
  var idx = -1;
  for (var i = 0; i < line.length; i++) {
    final c = line[i];
    if (c == '"') {
      inQuote = !inQuote;
    } else if (c == ':' && !inQuote) {
      idx = i;
      break;
    }
  }
  if (idx < 0) return null;
  final left = line.substring(0, idx).split(';');
  final params = <String, String>{};
  for (final p in left.skip(1)) {
    final eq = p.indexOf('=');
    if (eq > 0) {
      params[p.substring(0, eq).toUpperCase()] = p.substring(eq + 1).replaceAll('"', '');
    } else {
      params['TYPE'] = params.containsKey('TYPE') ? '${params['TYPE']},$p' : p; // vCard 2.1 "TEL;CELL:"
    }
  }
  final name = left.first.toUpperCase().replaceFirst(RegExp(r'^[^.]+\.'), ''); // "item1.TEL" -> "TEL"
  return _Line(name, params, line.substring(idx + 1));
}

String _unescape(String v) => v
    .replaceAll(RegExp(r'\\n', caseSensitive: false), '\n')
    .replaceAllMapped(RegExp(r'\\([,;\\])'), (m) => m[1]!)
    .trim();

DateParts? parseICalDate(String value) {
  final m = RegExp(r'^(\d{4})(\d{2})(\d{2})(?:T(\d{2})(\d{2})(\d{2})(Z)?)?').firstMatch(value.trim());
  if (m == null) return null;
  final y = int.parse(m[1]!), mo = int.parse(m[2]!), d = int.parse(m[3]!);
  if (m[4] != null && m[7] != null) {
    final dt = DateTime.utc(y, mo, d, int.parse(m[4]!), int.parse(m[5]!), int.parse(m[6]!)).toLocal();
    return DateParts(dt.year, dt.month, dt.day);
  }
  return DateParts(y, mo, d);
}

class ParsedCalendarEvent {
  final String? uid;
  final String summary;
  final OccasionType type;
  final String name;
  final DateParts date;
  final bool yearly;
  final String? freq;
  ParsedCalendarEvent({
    required this.uid,
    required this.summary,
    required this.type,
    required this.name,
    required this.date,
    required this.yearly,
    required this.freq,
  });
}

List<ParsedCalendarEvent> parseICS(String text) {
  final out = <ParsedCalendarEvent>[];
  Map<String, Object?>? cur;
  var depth = 0;
  for (final line in unfold(text).split('\n')) {
    final upper = line.toUpperCase();
    if (upper.startsWith('BEGIN:VEVENT')) {
      cur = {};
      depth = 0;
      continue;
    }
    if (cur == null) continue;
    if (upper.startsWith('END:VEVENT')) {
      final date = cur['date'] as DateParts?;
      if (date != null) {
        final summary = (cur['summary'] as String?) ?? '(untitled)';
        final type = classify(summary);
        final freq = cur['freq'] as String?;
        out.add(ParsedCalendarEvent(
          uid: cur['uid'] as String?,
          summary: summary,
          type: type,
          name: type == OccasionType.other ? '' : extractName(summary),
          date: date,
          yearly: freq == 'YEARLY',
          freq: freq,
        ));
      }
      cur = null;
      continue;
    }
    if (upper.startsWith('BEGIN:')) {
      depth++;
      continue;
    }
    if (upper.startsWith('END:')) {
      depth--;
      continue;
    }
    if (depth > 0) continue; // inside VALARM etc.
    final p = _parseLine(line);
    if (p == null) continue;
    switch (p.name) {
      case 'SUMMARY':
        cur['summary'] = _unescape(p.value);
      case 'UID':
        cur['uid'] = p.value.trim();
      case 'DTSTART':
        cur['date'] = parseICalDate(p.value);
      case 'RRULE':
        cur['freq'] = RegExp(r'FREQ=(\w+)', caseSensitive: false).firstMatch(p.value)?[1]?.toUpperCase();
    }
  }
  return out;
}

/// vCard dates: 1990-05-15, 19900515, --0515, --05-15. Years < 1900 mean "unknown".
DateParts? parseVDate(String? v) {
  if (v == null) return null;
  final s = v.trim();
  var m = RegExp(r'^--(\d{2})-?(\d{2})').firstMatch(s);
  if (m != null) return DateParts(null, int.parse(m[1]!), int.parse(m[2]!));
  m = RegExp(r'^(\d{4})-?(\d{2})-?(\d{2})').firstMatch(s);
  if (m != null) {
    final y = int.parse(m[1]!);
    return DateParts(y < 1900 ? null : y, int.parse(m[2]!), int.parse(m[3]!));
  }
  return null;
}

class ParsedVCard {
  final String name;
  final String phone;
  final DateParts? birthday;
  final DateParts? anniversary;
  ParsedVCard(this.name, this.phone, this.birthday, this.anniversary);
}

List<ParsedVCard> parseVCF(String text) {
  final out = <ParsedVCard>[];
  String? fn, n;
  DateParts? bday, anniv;
  List<(String, String)>? phones;
  for (final line in unfold(text).split('\n')) {
    final upper = line.toUpperCase();
    if (upper.startsWith('BEGIN:VCARD')) {
      fn = n = null;
      bday = anniv = null;
      phones = [];
      continue;
    }
    if (phones == null) continue;
    if (upper.startsWith('END:VCARD')) {
      final name = (fn?.isNotEmpty ?? false) ? fn! : (n ?? '');
      if (name.isNotEmpty) {
        final mobile = phones.firstWhere(
          (p) => RegExp('cell|mobile|iphone', caseSensitive: false).hasMatch(p.$2),
          orElse: () => phones!.isNotEmpty ? phones.first : ('', ''),
        );
        out.add(ParsedVCard(name, mobile.$1, bday, anniv));
      }
      phones = null;
      continue;
    }
    final p = _parseLine(line);
    if (p == null) continue;
    final val = _unescape(p.value);
    switch (p.name) {
      case 'FN':
        fn = val;
      case 'N':
        final parts = p.value.split(';');
        String at(int i) => i < parts.length ? parts[i] : '';
        n = [at(1), at(2), at(0)].where((x) => x.isNotEmpty).join(' ').trim();
      case 'TEL':
        phones.add((val, p.params['TYPE'] ?? ''));
      case 'BDAY':
        bday = parseVDate(val);
      case 'ANNIVERSARY' || 'X-ANNIVERSARY':
        anniv = parseVDate(val);
    }
  }
  return out;
}
