// Wish templates, festivals, placeholder filling and WhatsApp links.

import 'models.dart';

const languages = {'en': 'English', 'hi': 'हिन्दी', 'ta': 'தமிழ்', 'hinglish': 'Hinglish'};
const tones = {'warm': 'Warm', 'fun': 'Fun', 'formal': 'Formal'};

const placeholderHelp =
    '{first} first name · {name} full name · {age} age/years · {ordinal} 25th · {title} occasion · {sender} your name';

String fillTemplate(String text, Map<String, String?> ctx) =>
    text.replaceAllMapped(RegExp(r'\{(\w+)\}'), (m) => ctx[m[1]] ?? '');

/// Usable only when every placeholder it uses has a value (so no "Happy  birthday").
bool templateUsable(String text, Map<String, String?> ctx) => RegExp(r'\{(\w+)\}')
    .allMatches(text)
    .every((m) => (ctx[m[1]] ?? '').isNotEmpty);

String firstName(String name) {
  final parts = name.trim().split(RegExp(r'\s+'));
  return parts.isEmpty ? '' : parts.first;
}

/// Phone number in international format without '+', as wa.me expects.
String normalizePhone(String? raw, String countryCode) {
  if (raw == null) return '';
  final s = raw.trim();
  var d = s.replaceAll(RegExp(r'\D'), '');
  if (d.isEmpty) return '';
  if (s.startsWith('+')) return d;
  if (d.startsWith('00')) return d.substring(2);
  d = d.replaceFirst(RegExp(r'^0+'), '');
  final cc = countryCode.replaceAll(RegExp(r'\D'), '');
  if (cc.isNotEmpty && d.length <= 10) return '$cc$d';
  return d;
}

/// With a phone number: opens that chat. Without: WhatsApp lets you pick a chat or group.
Uri whatsappUri(String phone, String text) => phone.isEmpty
    ? Uri.parse('https://wa.me/?text=${Uri.encodeComponent(text)}')
    : Uri.parse('https://wa.me/$phone?text=${Uri.encodeComponent(text)}');

const builtinTemplates = <WishTemplate>[
  // Birthday: English
  WishTemplate(type: 'birthday', lang: 'en', tone: 'warm', text: 'Happy Birthday, {first}! 🎂🎉 Wishing you a year full of love, laughter and everything that makes you smile. Have a wonderful day!'),
  WishTemplate(type: 'birthday', lang: 'en', tone: 'warm', text: 'Happy {ordinal} Birthday, {first}! 🥳 May this new chapter bring you good health, happiness and success.'),
  WishTemplate(type: 'birthday', lang: 'en', tone: 'warm', text: 'Many happy returns of the day, {first}! 🎈 So grateful to have you in my life. Enjoy your special day to the fullest!'),
  WishTemplate(type: 'birthday', lang: 'en', tone: 'fun', text: 'Happy Birthday {first}! 🎂 You’re not getting older, you’re leveling up to v{age}.0 🚀 Hope the cake is as awesome as you!'),
  WishTemplate(type: 'birthday', lang: 'en', tone: 'fun', text: 'HBD {first}! 🎉 Another trip around the sun ☀️ Eat the cake, skip the calorie count, and party like there’s no Monday!'),
  WishTemplate(type: 'birthday', lang: 'en', tone: 'fun', text: 'Knock knock! 🚪 Who’s there? Your birthday wishes! 🎁 Happy Birthday {first}, have a blast! 🥳'),
  WishTemplate(type: 'birthday', lang: 'en', tone: 'formal', text: 'Dear {first}, wishing you a very happy birthday. May the year ahead bring you health, prosperity and continued success.'),
  WishTemplate(type: 'birthday', lang: 'en', tone: 'formal', text: 'Warm birthday greetings, {name}. Wishing you a joyful celebration and a successful year ahead.'),
  // Birthday: Hindi / Hinglish / Tamil
  WishTemplate(type: 'birthday', lang: 'hi', tone: 'warm', text: 'जन्मदिन की हार्दिक शुभकामनाएँ {first}! 🎂 आपका हर दिन खुशियों से भरा हो। 🎉'),
  WishTemplate(type: 'birthday', lang: 'hi', tone: 'warm', text: 'हैप्पी बर्थडे {first}! 🎈 भगवान आपको लंबी उम्र, अच्छी सेहत और ढेर सारी खुशियाँ दे।'),
  WishTemplate(type: 'birthday', lang: 'hi', tone: 'formal', text: 'आदरणीय {first} जी, जन्मदिन की हार्दिक बधाई। आपका आने वाला वर्ष मंगलमय हो। 🙏'),
  WishTemplate(type: 'birthday', lang: 'hinglish', tone: 'fun', text: 'Happy Birthday {first}! 🎂 Party kab de rahe ho? 😄 Bahut saari khushiyan aur success milein tumhe! 🥳'),
  WishTemplate(type: 'birthday', lang: 'hinglish', tone: 'warm', text: 'Janamdin ki dher saari shubhkamnayein {first}! 🎉 Hamesha muskurate raho aur khush raho. ❤️'),
  WishTemplate(type: 'birthday', lang: 'ta', tone: 'warm', text: 'இனிய பிறந்தநாள் நல்வாழ்த்துக்கள் {first}! 🎂 உங்கள் வாழ்வில் மகிழ்ச்சியும் வெற்றியும் என்றும் நிலைக்கட்டும்! 🎉'),
  WishTemplate(type: 'birthday', lang: 'ta', tone: 'warm', text: 'பிறந்தநாள் வாழ்த்துக்கள் {first}! 🎈 இந்த ஆண்டு உங்களுக்கு எல்லா நலன்களையும் தரட்டும்.'),
  WishTemplate(type: 'birthday', lang: 'ta', tone: 'formal', text: 'அன்புள்ள {first}, உங்களுக்கு இனிய பிறந்தநாள் நல்வாழ்த்துக்கள். நீடூழி வாழ்க! 🙏'),
  // Anniversary
  WishTemplate(type: 'anniversary', lang: 'en', tone: 'warm', text: 'Happy Anniversary, {first}! 💐 Wishing you both a lifetime of love and happiness together.'),
  WishTemplate(type: 'anniversary', lang: 'en', tone: 'warm', text: 'Happy {ordinal} Anniversary, {first}! 💞 {age} beautiful years and many more to come. Cheers to you both!'),
  WishTemplate(type: 'anniversary', lang: 'en', tone: 'fun', text: 'Happy Anniversary {first}! 🥂 Another year of putting up with each other, legends! 😄 Lots of love to you both.'),
  WishTemplate(type: 'anniversary', lang: 'en', tone: 'formal', text: 'Dear {first}, heartiest congratulations on your wedding anniversary. Wishing you both many more years of togetherness.'),
  WishTemplate(type: 'anniversary', lang: 'hi', tone: 'warm', text: 'शादी की सालगिरह की हार्दिक शुभकामनाएँ {first}! 💐 आपकी जोड़ी हमेशा सलामत रहे।'),
  WishTemplate(type: 'anniversary', lang: 'hinglish', tone: 'warm', text: 'Happy Anniversary {first}! 💞 Aap dono ki jodi hamesha aise hi bani rahe. ❤️'),
  WishTemplate(type: 'anniversary', lang: 'ta', tone: 'warm', text: 'இனிய திருமண நாள் நல்வாழ்த்துக்கள் {first}! 💐 உங்கள் அன்பு என்றும் பெருகட்டும்.'),
  // Other occasions
  WishTemplate(type: 'other', lang: 'en', tone: 'warm', text: 'Hi {first}, wishing you a wonderful {title}! 🎉'),
  WishTemplate(type: 'other', lang: 'en', tone: 'warm', text: 'Hi {first}! Thinking of you on {title}. Hope it’s a great one! 😊'),
  WishTemplate(type: 'other', lang: 'en', tone: 'formal', text: 'Dear {first}, best wishes on the occasion of {title}.'),
  WishTemplate(type: 'other', lang: 'hi', tone: 'warm', text: '{first}, {title} की हार्दिक शुभकामनाएँ! 🎉'),
  WishTemplate(type: 'other', lang: 'ta', tone: 'warm', text: '{first}, {title} நல்வாழ்த்துக்கள்! 🎉'),
  WishTemplate(type: 'any', lang: 'en', tone: 'warm', text: 'Hi {first}! 😊 '),
];

class Festival {
  final String name;
  final String emoji;
  final String text;
  const Festival(this.name, this.emoji, this.text);
}

const festivals = <Festival>[
  Festival('New Year', '🎆', 'Happy New Year, {first}! 🎆 Wishing you and your family a year full of joy, health and success.'),
  Festival('Pongal / Sankranti', '🌾', 'Happy Pongal / Makar Sankranti, {first}! 🌾🍯 May this harvest season bring abundance and happiness to your home.'),
  Festival('Tamil New Year', '🌸', 'இனிய தமிழ் புத்தாண்டு நல்வாழ்த்துக்கள் {first}! 🌸'),
  Festival('Holi', '🎨', 'Happy Holi, {first}! 🎨 May your life be as colourful as the festival itself.'),
  Festival('Eid', '🌙', 'Eid Mubarak, {first}! 🌙 Wishing you peace, happiness and prosperity.'),
  Festival('Raksha Bandhan', '🪢', 'Happy Raksha Bandhan, {first}! 🪢 Wishing you love and happiness always.'),
  Festival('Independence Day', '🇮🇳', 'Happy Independence Day, {first}! 🇮🇳 Jai Hind!'),
  Festival('Onam', '🌼', 'Happy Onam, {first}! 🌼 May this Onam bring prosperity and happiness to your family.'),
  Festival('Ganesh Chaturthi', '🐘', 'Happy Ganesh Chaturthi, {first}! 🐘 May Lord Ganesha remove all obstacles from your path.'),
  Festival('Navratri / Dussehra', '🏹', 'Happy Dussehra, {first}! 🏹 May good always triumph in your life.'),
  Festival('Diwali', '🪔', 'Happy Diwali, {first}! 🪔✨ May the festival of lights fill your home with joy, prosperity and happiness.'),
  Festival('Christmas', '🎄', 'Merry Christmas, {first}! 🎄🎁 Wishing you and your loved ones peace and joy.'),
  Festival('Custom message', '✍️', 'Hi {first}! '),
];
