/// Converts a Firestore REST "Value" object into a plain Dart value.
dynamic decodeFirestoreValue(Map<String, dynamic>? v) {
  if (v == null) return null;
  if (v.containsKey('nullValue')) return null;
  if (v.containsKey('stringValue')) return v['stringValue'] as String;
  if (v.containsKey('integerValue')) return int.tryParse('${v['integerValue']}');
  if (v.containsKey('doubleValue')) return (v['doubleValue'] as num).toDouble();
  if (v.containsKey('booleanValue')) return v['booleanValue'] as bool;
  if (v.containsKey('timestampValue')) return v['timestampValue'] as String;
  if (v.containsKey('mapValue')) {
    final fields = (v['mapValue']['fields'] ?? {}) as Map<String, dynamic>;
    return fields.map((k, val) =>
        MapEntry(k, decodeFirestoreValue(val as Map<String, dynamic>)));
  }
  if (v.containsKey('arrayValue')) {
    final values = (v['arrayValue']['values'] ?? []) as List;
    return values
        .map((e) => decodeFirestoreValue(e as Map<String, dynamic>))
        .toList();
  }
  return null;
}

Map<String, dynamic> decodeFields(Map<String, dynamic> fields) =>
    fields.map((k, v) => MapEntry(k, decodeFirestoreValue(v)));

String? _str(dynamic v) {
  if (v == null) return null;
  final s = '$v'.trim();
  return s.isEmpty ? null : s;
}

class PlaceImage {
  final String url;
  final String? credit;
  final String? license;
  const PlaceImage({required this.url, this.credit, this.license});

  static PlaceImage? fromJson(dynamic j) {
    if (j is! Map || _str(j['url']) == null) return null;
    return PlaceImage(
        url: j['url'], credit: _str(j['credit']), license: _str(j['license']));
  }

  Map<String, dynamic> toJson() =>
      {'url': url, 'credit': credit, 'license': license};
}

class Place {
  final String id;
  final String slug;
  final String category;
  final String name;
  final String? subcategory;
  final String? taluk;
  final String? address;
  final String? phone;
  final String? description;
  final String? howToReach;
  final String? type;
  final String? ownership;
  final PlaceImage? image;
  final int? featuredRank;
  final String? featuredUntil;
  final int views;

  const Place({
    required this.id,
    required this.slug,
    required this.category,
    required this.name,
    this.subcategory,
    this.taluk,
    this.address,
    this.phone,
    this.description,
    this.howToReach,
    this.type,
    this.ownership,
    this.image,
    this.featuredRank,
    this.featuredUntil,
    this.views = 0,
  });

  bool get isFeatured {
    if (featuredRank == null) return false;
    final until = featuredUntil == null ? null : DateTime.tryParse(featuredUntil!);
    return until == null || !until.isBefore(DateTime.now());
  }

  String get searchText => [name, subcategory, taluk, address, description, type]
      .whereType<String>()
      .join(' ')
      .toLowerCase();

  factory Place.fromJson(String id, Map<String, dynamic> j) => Place(
        id: id,
        slug: _str(j['slug']) ?? id,
        category: _str(j['category']) ?? 'other',
        name: _str(j['name']) ?? 'Unnamed',
        subcategory: _str(j['subcategory']),
        taluk: _str(j['taluk']),
        address: _str(j['address']),
        phone: _str(j['phone']),
        description: _str(j['description']),
        howToReach: _str(j['howToReach']),
        type: _str(j['type']),
        ownership: _str(j['ownership']),
        image: PlaceImage.fromJson(j['image']),
        featuredRank: j['featuredRank'] is int ? j['featuredRank'] : null,
        featuredUntil: _str(j['featuredUntil']),
        views: j['views'] is int ? j['views'] : 0,
      );

  Map<String, dynamic> toJson() => {
        'slug': slug,
        'category': category,
        'name': name,
        'subcategory': subcategory,
        'taluk': taluk,
        'address': address,
        'phone': phone,
        'description': description,
        'howToReach': howToReach,
        'type': type,
        'ownership': ownership,
        'image': image?.toJson(),
        'featuredRank': featuredRank,
        'featuredUntil': featuredUntil,
        'views': views,
      };
}

class Job {
  final String id;
  final String title;
  final String? businessName;
  final String? placeId;
  final String? taluk;
  final String? address;
  final String? jobType;
  final String? salary;
  final int? openings;
  final String? description;
  final String? phone;
  final String? expiresOn;
  final String? createdAt;

  const Job({
    required this.id,
    required this.title,
    this.businessName,
    this.placeId,
    this.taluk,
    this.address,
    this.jobType,
    this.salary,
    this.openings,
    this.description,
    this.phone,
    this.expiresOn,
    this.createdAt,
  });

  bool get isExpired {
    final d = expiresOn == null ? null : DateTime.tryParse(expiresOn!);
    if (d == null) return false;
    final today = DateTime.now();
    return d.isBefore(DateTime(today.year, today.month, today.day));
  }

  String get searchText => [title, businessName, taluk, address, jobType, description]
      .whereType<String>()
      .join(' ')
      .toLowerCase();

  /// Note: the Firestore document also contains `postedBy` (name / e-mail of
  /// the poster). It is intentionally NOT read or stored by the app.
  factory Job.fromJson(String id, Map<String, dynamic> j) => Job(
        id: id,
        title: _str(j['title']) ?? 'Job opening',
        businessName: _str(j['businessName']),
        placeId: _str(j['placeId']),
        taluk: _str(j['taluk']),
        address: _str(j['address']),
        jobType: _str(j['jobType']),
        salary: _str(j['salary']),
        openings: j['openings'] is int ? j['openings'] : null,
        description: _str(j['description']),
        phone: _str(j['phone']),
        expiresOn: _str(j['expiresOn']),
        createdAt: _str(j['createdAt']),
      );

  Map<String, dynamic> toJson() => {
        'title': title,
        'businessName': businessName,
        'placeId': placeId,
        'taluk': taluk,
        'address': address,
        'jobType': jobType,
        'salary': salary,
        'openings': openings,
        'description': description,
        'phone': phone,
        'expiresOn': expiresOn,
        'createdAt': createdAt,
      };
}
