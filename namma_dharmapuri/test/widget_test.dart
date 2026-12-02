import 'package:flutter_test/flutter_test.dart';
import 'package:namma_dharmapuri/models.dart';
import 'package:namma_dharmapuri/repository.dart';

Place _p(String category, String name, {String? sub, String? ownership}) =>
    Place.fromJson(name, {
      'category': category,
      'name': name,
      'subcategory': sub,
      'ownership': ownership,
    });

void main() {
  group('government / health filter', () {
    test('blocks excluded categories', () {
      expect(Repository.isAllowedPlace(_p('hospitals', 'City Care')), isFalse);
      expect(Repository.isAllowedPlace(_p('government_offices', 'Some Office')), isFalse);
    });

    test('blocks government and medical entries in allowed categories', () {
      expect(Repository.isAllowedPlace(_p('schools', 'Government Boys Higher Secondary School')), isFalse);
      expect(Repository.isAllowedPlace(_p('schools', 'Kendriya Vidyalaya, Dharmapuri', sub: 'Government')), isFalse);
      expect(Repository.isAllowedPlace(_p('colleges', 'Dharmapuri Medical College and Hospital', sub: 'Medical')), isFalse);
      expect(Repository.isAllowedPlace(_p('hotels', 'TTDC Hotel Tamilnadu')), isFalse);
      expect(Repository.isAllowedPlace(_p('schools', 'Some School', ownership: 'Government')), isFalse);
    });

    test('keeps normal businesses', () {
      expect(Repository.isAllowedPlace(_p('restaurants', 'Al Madina Biryani Hotel', sub: 'Biryani')), isTrue);
      expect(Repository.isAllowedPlace(_p('services', 'Royal Fitness Center', sub: 'Gym')), isTrue);
      expect(Repository.isAllowedPlace(_p('schools', 'Sri Vijay Vidyalaya', sub: 'Private')), isTrue);
    });
  });

  test('decodes Firestore REST values', () {
    final f = decodeFields({
      'name': {'stringValue': 'A'},
      'views': {'integerValue': '7'},
      'phone': {'nullValue': null},
      'image': {
        'mapValue': {
          'fields': {'url': {'stringValue': 'https://x/y.jpg'}}
        }
      },
    });
    final p = Place.fromJson('a', f);
    expect(p.name, 'A');
    expect(p.views, 7);
    expect(p.phone, isNull);
    expect(p.image?.url, 'https://x/y.jpg');
  });
}
