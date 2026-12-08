import 'package:flutter_test/flutter_test.dart';
import 'package:wishpal/core/dates.dart';
import 'package:wishpal/core/messages.dart';
import 'package:wishpal/core/models.dart';
import 'package:wishpal/core/parsers.dart';

void main() {
  group('dates', () {
    test('next occurrence rolls to next year once passed', () {
      final o = Occasion(type: OccasionType.birthday, month: 3, day: 10, year: 1990);
      expect(nextOccurrence(o, DateTime(2026, 3, 10)), DateTime(2026, 3, 10));
      expect(nextOccurrence(o, DateTime(2026, 3, 11)), DateTime(2027, 3, 10));
      expect(yearsOn(o, DateTime(2026, 3, 10)), 36);
    });

    test('leap-day birthday falls on 28 Feb in non-leap years', () {
      final o = Occasion(type: OccasionType.birthday, month: 2, day: 29);
      expect(occurrenceInYear(o, 2027), DateTime(2027, 2, 28));
      expect(occurrenceInYear(o, 2028), DateTime(2028, 2, 29));
    });

    test('one-time events only occur in their year', () {
      final o = Occasion(type: OccasionType.other, title: 'Exam', month: 5, day: 1, year: 2027, recurring: false);
      expect(occurrenceInYear(o, 2026), isNull);
      expect(nextOccurrence(o, DateTime(2026, 12, 8)), DateTime(2027, 5, 1));
      expect(nextOccurrence(o, DateTime(2027, 5, 2)), isNull);
    });

    test('upcoming sorts by days and respects window', () {
      final a = Occasion(type: OccasionType.birthday, month: 12, day: 20);
      final b = Occasion(type: OccasionType.birthday, month: 12, day: 9);
      final c = Occasion(type: OccasionType.birthday, month: 6, day: 1);
      final list = upcoming([a, b, c], DateTime(2026, 12, 8), 30);
      expect(list.map((o) => o.occasion), [b, a]);
      expect(list.first.inDays, 1);
    });

    test('daysBetween is DST-safe', () {
      expect(daysBetween(DateTime(2026, 3, 1), DateTime(2026, 4, 1)), 31);
    });

    test('ordinal, milestones and zodiac', () {
      expect([1, 2, 3, 4, 11, 12, 13, 21, 22, 101, 111].map(ordinal).toList(),
          ['1st', '2nd', '3rd', '4th', '11th', '12th', '13th', '21st', '22nd', '101st', '111th']);
      expect(milestone(OccasionType.birthday, 18), 'Turning 18!');
      expect(milestone(OccasionType.birthday, 19), isNull);
      expect(milestone(OccasionType.anniversary, 25), 'Silver anniversary');
      expect(zodiac(1, 19), '♑ Capricorn');
      expect(zodiac(1, 20), '♒ Aquarius');
      expect(zodiac(12, 25), '♑ Capricorn');
      expect(zodiac(8, 15), '♌ Leo');
    });
  });

  group('messages', () {
    test('phone normalisation', () {
      expect(normalizePhone('98765 43210', '91'), '919876543210');
      expect(normalizePhone('098765-43210', '91'), '919876543210');
      expect(normalizePhone('+1 (415) 555-0100', '91'), '14155550100');
      expect(normalizePhone('0044 20 7946 0958', '91'), '442079460958');
      expect(normalizePhone('919876543210', '91'), '919876543210');
      expect(normalizePhone('', '91'), '');
    });

    test('whatsapp links', () {
      expect(whatsappUri('919876543210', 'Hi & 🎉').toString(), 'https://wa.me/919876543210?text=Hi%20%26%20%F0%9F%8E%89');
      expect(whatsappUri('', 'Hi').toString(), 'https://wa.me/?text=Hi');
    });

    test('templates fill and skip when placeholders are missing', () {
      final ctx = {'first': 'Asha', 'age': null, 'ordinal': null};
      expect(fillTemplate('Happy Birthday {first}!', ctx), 'Happy Birthday Asha!');
      expect(templateUsable('Happy {ordinal} Birthday {first}', ctx), isFalse);
      expect(templateUsable('Happy Birthday {first}', ctx), isTrue);
    });

    test('every built-in template only uses known placeholders', () {
      const known = {'first', 'name', 'age', 'ordinal', 'title', 'sender'};
      for (final t in [...builtinTemplates.map((t) => t.text), ...festivals.map((f) => f.text)]) {
        for (final m in RegExp(r'\{(\w+)\}').allMatches(t)) {
          expect(known, contains(m[1]), reason: t);
        }
      }
    });
  });

  group('parsers', () {
    test('classify and extract names', () {
      expect(classify("Asha's Birthday 🎂"), OccasionType.birthday);
      expect(classify('Ravi & Priya wedding anniversary'), OccasionType.anniversary);
      expect(classify('Team standup'), OccasionType.other);
      expect(extractName("Asha's Birthday 🎂"), 'Asha');
      expect(extractName('Birthday of Ravi Kumar'), 'Ravi Kumar');
      expect(extractName('Happy Birthday: Meena'), 'Meena');
      expect(extractName('John Doe bday'), 'John Doe');
      expect(extractName("Mom & Dad's Wedding Anniversary"), 'Mom & Dad');
    });

    test('parse ICS with folding, all-day, yearly and alarms', () {
      const ics = 'BEGIN:VCALENDAR\r\nVERSION:2.0\r\n'
          'BEGIN:VEVENT\r\nUID:abc-1\r\nDTSTART;VALUE=DATE:19920415\r\nRRULE:FREQ=YEARLY\r\n'
          "SUMMARY:Asha's Birth\r\n day\r\n"
          'BEGIN:VALARM\r\nTRIGGER:-PT15M\r\nDESCRIPTION:ignore me\r\nEND:VALARM\r\nEND:VEVENT\r\n'
          'BEGIN:VEVENT\r\nUID:abc-2\r\nDTSTART:20270110T093000\r\nSUMMARY:Dentist\\, Dr. Rao\r\nEND:VEVENT\r\n'
          'BEGIN:VEVENT\r\nDTSTART;TZID="Asia/Kolkata":20261201T100000\r\nRRULE:FREQ=WEEKLY\r\nSUMMARY:Standup\r\nEND:VEVENT\r\n'
          'END:VCALENDAR\r\n';
      final events = parseICS(ics);
      expect(events, hasLength(3));
      expect(events[0].summary, "Asha's Birthday");
      expect(events[0].type, OccasionType.birthday);
      expect(events[0].name, 'Asha');
      expect(events[0].yearly, isTrue);
      expect((events[0].date.year, events[0].date.month, events[0].date.day), (1992, 4, 15));
      expect(events[1].summary, 'Dentist, Dr. Rao');
      expect(events[1].yearly, isFalse);
      expect(events[2].freq, 'WEEKLY');
      expect(events[2].date.day, 1);
    });

    test('parse vCard 3/4 and Apple quirks', () {
      const vcf = 'BEGIN:VCARD\nVERSION:3.0\nFN:Asha Iyer\nN:Iyer;Asha;;;\n'
          'TEL;TYPE=HOME:044 1234\nTEL;TYPE=CELL:+91 98765 43210\nBDAY:1990-05-15\nEND:VCARD\n'
          'BEGIN:VCARD\nVERSION:2.1\nN:Kumar;Ravi\nTEL;CELL:9876500000\nBDAY:--0704\nX-ANNIVERSARY:2015-02-20\nEND:VCARD\n'
          'BEGIN:VCARD\nVERSION:3.0\nFN:Meena\nitem1.TEL:12345\nBDAY;VALUE=date:1604-11-02\nEND:VCARD\n';
      final cards = parseVCF(vcf);
      expect(cards, hasLength(3));
      expect(cards[0].name, 'Asha Iyer');
      expect(cards[0].phone, '+91 98765 43210');
      expect(cards[0].birthday.toString(), '1990-5-15');
      expect(cards[1].name, 'Ravi Kumar');
      expect(cards[1].phone, '9876500000');
      expect(cards[1].birthday!.year, isNull);
      expect(cards[1].anniversary.toString(), '2015-2-20');
      expect(cards[2].phone, '12345');
      expect(cards[2].birthday!.year, isNull);
      expect(cards[2].birthday!.month, 11);
    });
  });
}
