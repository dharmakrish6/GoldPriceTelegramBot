import 'package:material_ui/material_ui.dart';

/// Central configuration for Namma Dharmapuri.
///
/// The app reads public, approved listings from the same Firestore project
/// that powers mydharmapuri.com, but deliberately leaves out government and
/// health data (government offices, hospitals, government-run schools and
/// colleges, medical institutions). Keeping that data out avoids the Play
/// Store "Government apps" and "Health apps" policy requirements.
class AppConfig {
  static const appName = 'Namma Dharmapuri';
  static const website = 'https://mydharmapuri.com';
  static const privacyPolicyUrl = 'https://mydharmapuri.com/privacy';
  static const termsUrl = 'https://mydharmapuri.com/terms';
  static const supportEmail = 'support@mydharmapuri.com';

  static const firebaseProjectId = 'dharmapuri-directory';
  static const firestoreBase =
      'https://firestore.googleapis.com/v1/projects/$firebaseProjectId/databases/(default)/documents';

  /// Only these categories are requested from Firestore. Government offices
  /// and hospitals are never downloaded.
  static const allowedCategories = <String>[
    'restaurants',
    'hotels',
    'showrooms',
    'services',
    'sightseeing',
    'schools',
    'colleges',
  ];

  /// A second, client-side safety net: any listing whose name, sub-category,
  /// type or ownership matches one of these is hidden, even inside an allowed
  /// category (e.g. "Government Higher Secondary School", "Medical College").
  static final blockedPattern = RegExp(
    r'\b(govt|government|kendriya vidyalaya|collectorate|police|panchayat|'
    r'municipal|corporation office|taluk office|tahsildar|court|ttdc|'
    r'hospital|clinic|medical|pharmacy|pharma|health|nursing|dispensary|'
    r'diagnostic|scan centre|laborator(y|ies)|dental|ayush|siddha)\b',
    caseSensitive: false,
  );

  /// Taluks / areas used on the website, in display order.
  static const areas = <String>[
    'Dharmapuri',
    'Harur',
    'Palacode',
    'Pennagaram',
    'Pappireddipatti',
    'Nallampalli',
    'Karimangalam',
  ];
}

class CategoryInfo {
  final String id;
  final String label;
  final String tamil;
  final IconData icon;
  final Color color;
  const CategoryInfo(this.id, this.label, this.tamil, this.icon, this.color);
}

const categories = <CategoryInfo>[
  CategoryInfo('restaurants', 'Restaurants', 'உணவகங்கள்',
      Icons.restaurant_rounded, Color(0xFFD9822B)),
  CategoryInfo('hotels', 'Hotels & Stay', 'தங்கும் விடுதிகள்',
      Icons.hotel_rounded, Color(0xFF3A7CA5)),
  CategoryInfo('showrooms', 'Shops & Showrooms', 'கடைகள்',
      Icons.storefront_rounded, Color(0xFF8E5BB5)),
  CategoryInfo('services', 'Local Services', 'சேவைகள்',
      Icons.handyman_rounded, Color(0xFF2E8B6E)),
  CategoryInfo('sightseeing', 'Places to Visit', 'சுற்றுலா',
      Icons.landscape_rounded, Color(0xFF4F8A2B)),
  CategoryInfo('schools', 'Schools', 'பள்ளிகள்',
      Icons.school_rounded, Color(0xFFB5543B)),
  CategoryInfo('colleges', 'Colleges', 'கல்லூரிகள்',
      Icons.menu_book_rounded, Color(0xFF5C6BC0)),
];

CategoryInfo categoryById(String id) => categories.firstWhere(
      (c) => c.id == id,
      orElse: () => const CategoryInfo(
          'other', 'Other', 'மற்றவை', Icons.place_rounded, Color(0xFF607D8B)),
    );
