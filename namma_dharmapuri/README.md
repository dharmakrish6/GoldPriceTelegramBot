# Namma Dharmapuri (நம்ம தர்மபுரி)

A native Flutter Android app for local listings in Dharmapuri district, built on the same Firebase data as [mydharmapuri.com](https://mydharmapuri.com).
Government and health data (government offices, hospitals, government schools and colleges, medical institutions) are deliberately left out. See `lib/config.dart`.

- **Screens:** Home (categories, featured, areas), Category list with area/sub-category filters, Area view, Place detail (call, directions, share, save, report), Search, Jobs, Saved places, About (disclaimer, privacy, licences)
- **Data:** read-only Firestore REST API (`places`, `jobs`, approved only), cached on the device for offline use
- **Permissions:** INTERNET only. No login, ads or analytics.

```bash
flutter pub get
flutter test
flutter build appbundle --release
```

See **[PLAY_STORE.md](PLAY_STORE.md)** for signing, Play Console answers and the store listing text.
