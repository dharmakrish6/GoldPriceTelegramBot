import 'dart:math';

enum OccasionType { birthday, anniversary, other }

extension OccasionTypeX on OccasionType {
  String get emoji => switch (this) {
        OccasionType.birthday => '🎂',
        OccasionType.anniversary => '💐',
        OccasionType.other => '📅',
      };
  String get label => switch (this) {
        OccasionType.birthday => 'Birthday',
        OccasionType.anniversary => 'Anniversary',
        OccasionType.other => 'Other',
      };
}

OccasionType occasionTypeFrom(String? s) =>
    OccasionType.values.firstWhere((t) => t.name == s, orElse: () => OccasionType.other);

String newId() {
  final r = Random();
  return DateTime.now().microsecondsSinceEpoch.toRadixString(36) +
      r.nextInt(1 << 32).toRadixString(36);
}

const relations = ['Family', 'Friend', 'Partner', 'Colleague', 'Client', 'Neighbour', 'Other'];

/// A person you want to wish.
class Person {
  String id;
  String name;
  String phone; // raw, as typed; normalised when sending
  String relation;
  String notes; // gift ideas, likes, reminders
  String? deviceContactId;
  bool favourite;

  Person({
    String? id,
    required this.name,
    this.phone = '',
    this.relation = 'Friend',
    this.notes = '',
    this.deviceContactId,
    this.favourite = false,
  }) : id = id ?? newId();

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'phone': phone,
        'relation': relation,
        'notes': notes,
        'deviceContactId': deviceContactId,
        'favourite': favourite,
      };

  factory Person.fromJson(Map<String, dynamic> j) => Person(
        id: j['id'] as String?,
        name: j['name'] as String? ?? '',
        phone: j['phone'] as String? ?? '',
        relation: j['relation'] as String? ?? 'Friend',
        notes: j['notes'] as String? ?? '',
        deviceContactId: j['deviceContactId'] as String?,
        favourite: j['favourite'] as bool? ?? false,
      );
}

/// A birthday, anniversary or any other dated reminder.
class Occasion {
  String id;
  String? personId;
  OccasionType type;
  String title; // used for "other" occasions
  int month; // 1-12
  int day;
  int? year; // birth / wedding year (for age), or the date's year for one-time events
  bool recurring; // yearly
  String source; // manual | calendar | contacts | file
  String? externalId; // calendar event id / ICS UID, for de-duplication

  Occasion({
    String? id,
    this.personId,
    required this.type,
    this.title = '',
    required this.month,
    required this.day,
    this.year,
    this.recurring = true,
    this.source = 'manual',
    this.externalId,
  }) : id = id ?? newId();

  Map<String, dynamic> toJson() => {
        'id': id,
        'personId': personId,
        'type': type.name,
        'title': title,
        'month': month,
        'day': day,
        'year': year,
        'recurring': recurring,
        'source': source,
        'externalId': externalId,
      };

  factory Occasion.fromJson(Map<String, dynamic> j) => Occasion(
        id: j['id'] as String?,
        personId: j['personId'] as String?,
        type: occasionTypeFrom(j['type'] as String?),
        title: j['title'] as String? ?? '',
        month: j['month'] as int,
        day: j['day'] as int,
        year: j['year'] as int?,
        recurring: j['recurring'] as bool? ?? true,
        source: j['source'] as String? ?? 'manual',
        externalId: j['externalId'] as String?,
      );
}

/// A record that you sent a wish.
class WishLog {
  String id;
  String? occasionId;
  String? personId;
  DateTime at;
  String label;
  String message;

  WishLog({
    String? id,
    this.occasionId,
    this.personId,
    required this.at,
    required this.label,
    this.message = '',
  }) : id = id ?? newId();

  Map<String, dynamic> toJson() => {
        'id': id,
        'occasionId': occasionId,
        'personId': personId,
        'at': at.toIso8601String(),
        'label': label,
        'message': message,
      };

  factory WishLog.fromJson(Map<String, dynamic> j) => WishLog(
        id: j['id'] as String?,
        occasionId: j['occasionId'] as String?,
        personId: j['personId'] as String?,
        at: DateTime.parse(j['at'] as String),
        label: j['label'] as String? ?? '',
        message: j['message'] as String? ?? '',
      );
}

/// A message template. `type` is an [OccasionType] name or 'any'.
class WishTemplate {
  final String id;
  final String type;
  final String lang;
  final String tone;
  final String text;
  final bool custom;

  const WishTemplate({
    this.id = '',
    required this.type,
    required this.lang,
    required this.tone,
    required this.text,
    this.custom = false,
  });

  Map<String, dynamic> toJson() => {'id': id, 'type': type, 'lang': lang, 'tone': tone, 'text': text};

  factory WishTemplate.fromJson(Map<String, dynamic> j) => WishTemplate(
        id: j['id'] as String? ?? newId(),
        type: j['type'] as String? ?? 'any',
        lang: j['lang'] as String? ?? 'en',
        tone: j['tone'] as String? ?? 'warm',
        text: j['text'] as String? ?? '',
        custom: true,
      );
}

class AppSettings {
  String countryCode;
  String senderName;
  bool appendSignature;
  bool notificationsOn;
  int notifyHour;
  int notifyMinute;
  int remindDaysBefore; // 0 = only on the day
  int upcomingDays;
  String lang; // preferred template language
  String tone; // 'any' or a tone
  String themeMode; // system | light | dark

  AppSettings({
    this.countryCode = '91',
    this.senderName = '',
    this.appendSignature = false,
    this.notificationsOn = true,
    this.notifyHour = 9,
    this.notifyMinute = 0,
    this.remindDaysBefore = 1,
    this.upcomingDays = 30,
    this.lang = 'en',
    this.tone = 'any',
    this.themeMode = 'system',
  });

  Map<String, dynamic> toJson() => {
        'countryCode': countryCode,
        'senderName': senderName,
        'appendSignature': appendSignature,
        'notificationsOn': notificationsOn,
        'notifyHour': notifyHour,
        'notifyMinute': notifyMinute,
        'remindDaysBefore': remindDaysBefore,
        'upcomingDays': upcomingDays,
        'lang': lang,
        'tone': tone,
        'themeMode': themeMode,
      };

  factory AppSettings.fromJson(Map<String, dynamic> j) {
    final d = AppSettings();
    return AppSettings(
      countryCode: j['countryCode'] as String? ?? d.countryCode,
      senderName: j['senderName'] as String? ?? d.senderName,
      appendSignature: j['appendSignature'] as bool? ?? d.appendSignature,
      notificationsOn: j['notificationsOn'] as bool? ?? d.notificationsOn,
      notifyHour: j['notifyHour'] as int? ?? d.notifyHour,
      notifyMinute: j['notifyMinute'] as int? ?? d.notifyMinute,
      remindDaysBefore: j['remindDaysBefore'] as int? ?? d.remindDaysBefore,
      upcomingDays: j['upcomingDays'] as int? ?? d.upcomingDays,
      lang: j['lang'] as String? ?? d.lang,
      tone: j['tone'] as String? ?? d.tone,
      themeMode: j['themeMode'] as String? ?? d.themeMode,
    );
  }
}
