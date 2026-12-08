import 'models.dart';

DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

/// Whole calendar days from [a] to [b] (DST-safe).
int daysBetween(DateTime a, DateTime b) =>
    DateTime.utc(b.year, b.month, b.day).difference(DateTime.utc(a.year, a.month, a.day)).inDays;

bool isLeap(int y) => (y % 4 == 0 && y % 100 != 0) || y % 400 == 0;

int daysInMonth(int month, [int? year]) {
  const d = [31, 29, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31];
  if (month == 2 && year != null && !isLeap(year)) return 28;
  return d[month - 1];
}

const monthNames = [
  'January', 'February', 'March', 'April', 'May', 'June', 'July', 'August',
  'September', 'October', 'November', 'December',
];
const monthShort = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

String formatDayMonth(int month, int day) => '$day ${monthShort[month - 1]}';

DateTime? occurrenceInYear(Occasion o, int y) {
  if (!o.recurring) return o.year == y ? DateTime(y, o.month, o.day) : null;
  if (o.year != null && y < o.year!) return null;
  var day = o.day;
  if (o.month == 2 && day == 29 && !isLeap(y)) day = 28; // leap-day birthdays
  return DateTime(y, o.month, day);
}

DateTime? nextOccurrence(Occasion o, DateTime from) {
  final today = dateOnly(from);
  for (var y = today.year; y <= today.year + 1; y++) {
    final d = occurrenceInYear(o, y);
    if (d != null && !d.isBefore(today)) return d;
  }
  return null;
}

/// Age on a birthday / years married on an anniversary.
int? yearsOn(Occasion o, DateTime date) {
  if (o.year == null || !o.recurring) return null;
  final n = date.year - o.year!;
  return n > 0 ? n : null;
}

class Occurrence {
  final Occasion occasion;
  final DateTime date;
  final int inDays;
  final int? years;
  const Occurrence(this.occasion, this.date, this.inDays, this.years);
}

List<Occurrence> upcoming(Iterable<Occasion> list, DateTime from, int days) {
  final out = <Occurrence>[];
  for (final o in list) {
    final d = nextOccurrence(o, from);
    if (d == null) continue;
    final inDays = daysBetween(from, d);
    if (inDays <= days) out.add(Occurrence(o, d, inDays, yearsOn(o, d)));
  }
  out.sort((a, b) => a.inDays != b.inDays ? a.inDays - b.inDays : a.occasion.type.index - b.occasion.type.index);
  return out;
}

List<Occurrence> occurrencesOn(Iterable<Occasion> list, DateTime date, {DateTime? today}) {
  final out = <Occurrence>[];
  final t = today ?? DateTime.now();
  for (final o in list) {
    final d = occurrenceInYear(o, date.year);
    if (d != null && d.month == date.month && d.day == date.day) {
      out.add(Occurrence(o, d, daysBetween(t, d), yearsOn(o, d)));
    }
  }
  return out;
}

String ordinal(int n) {
  final v = n % 100;
  if (v >= 11 && v <= 13) return '${n}th';
  return switch (n % 10) { 1 => '${n}st', 2 => '${n}nd', 3 => '${n}rd', _ => '${n}th' };
}

const _birthdayMilestones = {1, 10, 13, 16, 18, 21, 25, 30, 40, 50, 60, 70, 75, 80, 90, 100};
const _anniversaryNames = {
  1: 'Paper', 5: 'Wood', 10: 'Tin', 15: 'Crystal', 20: 'China', 25: 'Silver',
  30: 'Pearl', 40: 'Ruby', 50: 'Golden', 60: 'Diamond',
};

String? milestone(OccasionType type, int? years) {
  if (years == null) return null;
  if (type == OccasionType.birthday && _birthdayMilestones.contains(years)) return 'Turning $years!';
  if (type == OccasionType.anniversary) {
    final name = _anniversaryNames[years];
    if (name != null) return '$name anniversary';
    if (years % 5 == 0) return '$years-year milestone';
  }
  return null;
}

const _zodiac = [
  (20, '♑ Capricorn'), (19, '♒ Aquarius'), (21, '♓ Pisces'), (20, '♈ Aries'),
  (21, '♉ Taurus'), (21, '♊ Gemini'), (23, '♋ Cancer'), (23, '♌ Leo'),
  (23, '♍ Virgo'), (23, '♎ Libra'), (22, '♏ Scorpio'), (22, '♐ Sagittarius'),
];

String zodiac(int month, int day) {
  final (start, sign) = _zodiac[month - 1];
  return day < start ? sign : _zodiac[month % 12].$2;
}

String countdownLabel(int inDays) => switch (inDays) {
      0 => 'Today',
      1 => 'Tomorrow',
      < 7 => 'In $inDays days',
      < 14 => 'Next week',
      _ => 'In $inDays days',
    };
