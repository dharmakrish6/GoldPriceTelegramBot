import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'config.dart';
import 'models.dart';

/// Loads listings from Firestore (public REST API, read-only), filters out
/// government / health data, and caches everything on the device so the app
/// keeps working offline.
class Repository extends ChangeNotifier {
  static const _placesKey = 'cache_places_v1';
  static const _jobsKey = 'cache_jobs_v1';
  static const _syncedKey = 'cache_synced_at_v1';
  static const _favKey = 'favourites_v1';

  final http.Client _client;
  Repository({http.Client? client}) : _client = client ?? http.Client();

  List<Place> places = [];
  List<Job> jobs = [];
  Set<String> favourites = {};
  DateTime? lastSynced;
  bool loading = false;
  String? error;

  bool get hasData => places.isNotEmpty;

  /// Returns true when a listing may be shown in the app.
  static bool isAllowedPlace(Place p) {
    if (!AppConfig.allowedCategories.contains(p.category)) return false;
    final text = [p.name, p.subcategory, p.type, p.ownership]
        .whereType<String>()
        .join(' ');
    return !AppConfig.blockedPattern.hasMatch(text);
  }

  static bool isAllowedJob(Job j) {
    if (j.isExpired) return false;
    final text = [j.title, j.businessName, j.description]
        .whereType<String>()
        .join(' ');
    return !AppConfig.blockedPattern.hasMatch(text);
  }

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    favourites = (prefs.getStringList(_favKey) ?? []).toSet();
    try {
      final p = prefs.getString(_placesKey);
      final j = prefs.getString(_jobsKey);
      if (p != null) {
        places = (jsonDecode(p) as Map<String, dynamic>)
            .entries
            .map((e) => Place.fromJson(e.key, e.value as Map<String, dynamic>))
            .where(isAllowedPlace)
            .toList();
        _sortPlaces();
      }
      if (j != null) {
        jobs = (jsonDecode(j) as Map<String, dynamic>)
            .entries
            .map((e) => Job.fromJson(e.key, e.value as Map<String, dynamic>))
            .where(isAllowedJob)
            .toList();
        _sortJobs();
      }
      final s = prefs.getString(_syncedKey);
      lastSynced = s == null ? null : DateTime.tryParse(s);
    } catch (_) {
      // Corrupt cache: ignore, a fresh sync will replace it.
    }
    notifyListeners();
    refresh();
  }

  Future<void> refresh() async {
    if (loading) return;
    loading = true;
    error = null;
    notifyListeners();
    try {
      final results = await Future.wait([_fetchPlaces(), _fetchJobs()]);
      places = (results[0] as List<Place>).where(isAllowedPlace).toList();
      jobs = (results[1] as List<Job>).where(isAllowedJob).toList();
      _sortPlaces();
      _sortJobs();
      lastSynced = DateTime.now();
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_placesKey,
          jsonEncode({for (final p in places) p.id: p.toJson()}));
      await prefs.setString(
          _jobsKey, jsonEncode({for (final j in jobs) j.id: j.toJson()}));
      await prefs.setString(_syncedKey, lastSynced!.toIso8601String());
    } catch (e) {
      error = hasData
          ? 'Showing saved data. Could not refresh – check your internet.'
          : 'Could not load listings. Please check your internet connection and try again.';
      debugPrint('Sync failed: $e');
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  Future<List<Map<String, dynamic>>> _runQuery(
      Map<String, dynamic> structuredQuery) async {
    final res = await _client
        .post(
          Uri.parse('${AppConfig.firestoreBase}:runQuery'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({'structuredQuery': structuredQuery}),
        )
        .timeout(const Duration(seconds: 25));
    if (res.statusCode != 200) {
      throw Exception('Firestore ${res.statusCode}');
    }
    final list = jsonDecode(utf8.decode(res.bodyBytes)) as List;
    return list
        .whereType<Map<String, dynamic>>()
        .where((e) => e['document'] != null)
        .map((e) => e['document'] as Map<String, dynamic>)
        .toList();
  }

  static Map<String, dynamic> _eq(String field, String value) => {
        'fieldFilter': {
          'field': {'fieldPath': field},
          'op': 'EQUAL',
          'value': {'stringValue': value},
        }
      };

  static String _docId(Map<String, dynamic> doc) =>
      (doc['name'] as String).split('/').last;

  Future<List<Place>> _fetchPlaces() async {
    final docs = await _runQuery({
      'from': [
        {'collectionId': 'places'}
      ],
      'where': {
        'compositeFilter': {
          'op': 'AND',
          'filters': [
            _eq('status', 'approved'),
            {
              'fieldFilter': {
                'field': {'fieldPath': 'category'},
                'op': 'IN',
                'value': {
                  'arrayValue': {
                    'values': [
                      for (final c in AppConfig.allowedCategories)
                        {'stringValue': c}
                    ]
                  }
                },
              }
            },
          ],
        }
      },
    });
    return docs
        .map((d) => Place.fromJson(
            _docId(d), decodeFields((d['fields'] ?? {}) as Map<String, dynamic>)))
        .toList();
  }

  Future<List<Job>> _fetchJobs() async {
    final docs = await _runQuery({
      // Only request the public job fields: the poster's personal details
      // (`postedBy`) are never downloaded.
      'select': {
        'fields': [
          for (final f in const [
            'title', 'businessName', 'placeId', 'taluk', 'address', 'jobType',
            'salary', 'openings', 'description', 'phone', 'expiresOn', 'createdAt',
          ])
            {'fieldPath': f}
        ]
      },
      'from': [
        {'collectionId': 'jobs'}
      ],
      'where': _eq('status', 'approved'),
    });
    return docs
        .map((d) => Job.fromJson(
            _docId(d), decodeFields((d['fields'] ?? {}) as Map<String, dynamic>)))
        .toList();
  }

  void _sortPlaces() {
    places.sort((a, b) {
      final fa = a.isFeatured ? a.featuredRank! : 1 << 20;
      final fb = b.isFeatured ? b.featuredRank! : 1 << 20;
      if (fa != fb) return fa.compareTo(fb);
      return a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });
  }

  void _sortJobs() {
    jobs.sort((a, b) => (b.createdAt ?? '').compareTo(a.createdAt ?? ''));
  }

  // ---- Queries used by the UI ----

  List<Place> byCategory(String category, {String? area}) => places
      .where((p) =>
          p.category == category && (area == null || p.taluk == area))
      .toList();

  List<Place> featured() => places.where((p) => p.isFeatured).toList();

  List<Place> byArea(String area) =>
      places.where((p) => p.taluk == area).toList();

  int countFor(String category) =>
      places.where((p) => p.category == category).length;

  List<Place> searchPlaces(String q) {
    final terms = q.toLowerCase().split(RegExp(r'\s+')).where((t) => t.isNotEmpty);
    if (terms.isEmpty) return [];
    return places
        .where((p) => terms.every((t) => p.searchText.contains(t)))
        .toList();
  }

  List<Job> searchJobs(String q) {
    final terms = q.toLowerCase().split(RegExp(r'\s+')).where((t) => t.isNotEmpty);
    if (terms.isEmpty) return [];
    return jobs.where((j) => terms.every((t) => j.searchText.contains(t))).toList();
  }

  Place? placeById(String? id) {
    if (id == null) return null;
    for (final p in places) {
      if (p.id == id || p.slug == id) return p;
    }
    return null;
  }

  // ---- Favourites (stored only on this device) ----

  bool isFavourite(String id) => favourites.contains(id);

  Future<void> toggleFavourite(String id) async {
    if (!favourites.remove(id)) favourites.add(id);
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_favKey, favourites.toList());
  }

  List<Place> favouritePlaces() =>
      places.where((p) => favourites.contains(p.id)).toList();
}
