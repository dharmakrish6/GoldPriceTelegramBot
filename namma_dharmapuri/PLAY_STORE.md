# Namma Dharmapuri – Play Store submission guide

Package name: `com.mydharmapuri.nammadharmapuri` · Version `1.0.0 (1)`

This package name is new on purpose. The earlier, rejected app cannot be reused, and Play does not allow re-publishing a package name that belonged to a removed app.

> **Important:** If the whole **developer account** was terminated (not just the app), Google does not allow opening a new account to publish. That counts as ban evasion and the new account gets terminated too. In that case, file an appeal for the old account first. This guide assumes only the earlier *app* was rejected or suspended.

## Why this version should pass review

| Earlier rejection risk | What this app does |
|---|---|
| **Government apps policy** (presenting government info without authorisation) | All government offices, government schools and colleges, TTDC and police/collectorate entries are excluded. The server query only asks for allowed categories, and a second filter in the app removes anything matching government terms (`lib/config.dart`). The About screen carries a "not affiliated with any government" disclaimer. |
| **Health apps policy / Health declaration** | Hospitals, clinics, medical colleges, pharmacies and labs are excluded. There is no health content. |
| **Minimum functionality / webview spam** | A fully native Flutter app with categories, area filters, search, place details, call, directions, share, saved places, jobs, and offline cache. No webview. |
| **Data safety mismatch** | No login, no analytics, no ads, no permissions except INTERNET. The Data safety answers below match the code exactly. |
| **Broken privacy policy link** | `mydharmapuri.com/privacy` currently returns 404, so upload `store/privacy-policy.html` there **before** submitting. |

## Before you submit (must do)

1. **Host the privacy policy** at `https://mydharmapuri.com/privacy`, using the content of `store/privacy-policy.html`. Open it on your phone to confirm it loads.
2. **Check the support e-mail.** The app and policy use `support@mydharmapuri.com`. If you use a different address, change `supportEmail` in `lib/config.dart` and the policy, then rebuild.
3. **Back up the upload key** (`namma-dharmapuri-upload.jks` and `key.properties`) in at least two safe places, such as a password manager or Google Drive. Never commit them to git.
4. Turn on **Play App Signing** when you create the app (it's the default).

## Play Console answers

**Create app**
- App name: `Namma Dharmapuri`
- Default language: English (India) – en-IN
- App or game: App · Free

**Store listing**
- Short description (max 80 chars):
  `Find restaurants, hotels, shops, services, places to visit & jobs in Dharmapuri`
- Full description:

```
Namma Dharmapuri (நம்ம தர்மபுரி) is your local guide to Dharmapuri district.

Find the best places around you:
• Restaurants – biryani, vegetarian, South Indian, fast food and more
• Hotels & stays – business hotels, budget lodges and resorts
• Shops & showrooms – jewellery, two-wheelers, cars, electronics, mobiles, furniture
• Local services – gyms, beauty parlours, RO water purifier service
• Places to visit – Hogenakkal Falls and other sightseeing spots
• Private schools and colleges
• Local job openings posted by Dharmapuri businesses

Features:
• Browse by category or by area – Dharmapuri, Harur, Palacode, Pennagaram, Pappireddipatti, Nallampalli and Karimangalam
• Fast search across all listings
• One-tap Call and Directions
• Save your favourite places
• Share listings with friends on WhatsApp
• Works offline after the first load
• No sign-in, no ads, no tracking

Business owners can add or update their listing at mydharmapuri.com.

Namma Dharmapuri is an independent, privately run app and is not affiliated with any government body.
```

- App icon: `store/play-icon-512.png` (512×512)
- Feature graphic (1024×500): required. Use the green brand colour `#133A2B` with the logo and the text "Namma Dharmapuri".
- Phone screenshots: at least 2 (use 4–6). Take them on a real phone: Home, a category list, a place detail, Search, Jobs, About.
- Category: **Travel & Local** · Tags: Local, Travel guide
- Contact e-mail: your support e-mail · Website: https://mydharmapuri.com

**App content**
- Privacy policy: `https://mydharmapuri.com/privacy`
- Ads: **No, my app does not contain ads**
- App access: **All functionality is available without special access** (no login)
- Content rating questionnaire: Category "Reference, News, or Educational" → answer **No** to every violence, sexual, language, drugs, gambling and user-interaction question. Expected rating: Everyone / 3+.
  - "Does the app let users interact or exchange content?" → **No.** The app is read-only, and jobs are only displayed.
  - "Does the app share the user's location?" → **No**
- Target audience: **18 and over** (choose only adult age groups). This avoids the Families policy review. Answer "No" to "appeals to children".
- News app: **No**
- COVID-19 contact tracing/status: **No, publicly available app**
- **Data safety:**
  - Does your app collect or share any required user data types? → **No**
  - (The app sends no personal data. Saved places and the listing cache stay on the device.)
  - Is all user data encrypted in transit? → Yes (HTTPS only)
- Government apps: **No.** The app is not developed by or on behalf of a government.
- Financial features: **None**
- Health apps: **My app does not have any health features**
- Advertising ID: **No** (the app doesn't use it)

**Release**
- Production (or start with **Internal testing**, then **Closed testing**).
  - **Note:** New *personal* developer accounts created after Nov 2023 must run a closed test with **at least 12 testers for 14 consecutive days** before production access is granted.
- Upload `app-release.aab`.
- Release notes: `First release of Namma Dharmapuri – browse local restaurants, hotels, shops, services, places to visit and jobs in Dharmapuri.`
- Countries: India (you can add more later)

## Rebuilding

```bash
flutter pub get
flutter test
flutter build appbundle --release
# output: build/app/outputs/bundle/release/app-release.aab
```

For each new upload, increase `version:` in `pubspec.yaml` (e.g. `1.0.1+2`; the number after `+` must always go up).

Release signing uses `android/key.properties` (git-ignored):

```
storePassword=...
keyPassword=...
keyAlias=upload
storeFile=/absolute/path/to/namma-dharmapuri-upload.jks
```

Without that file, the build is signed with the debug key, which Play will refuse.

## Data source

Listings are read (read-only, no API key needed) from the public Firestore REST API of Firebase project `dharmapuri-directory`:
- `places`: `status == "approved"` and `category IN [restaurants, hotels, showrooms, services, sightseeing, schools, colleges]`
- `jobs`: `status == "approved"`, hiding expired ones. Only public job fields are requested; the poster's name/e-mail (`postedBy`) is never downloaded.

To change what is shown, edit `allowedCategories` and `blockedPattern` in `lib/config.dart`.
