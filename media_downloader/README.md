# Media Downloader (Flutter, Android)

Download videos or audio only from YouTube, Instagram, X/Twitter, TikTok, Facebook, Reddit, Vimeo,
SoundCloud and [1000+ other sites](https://github.com/yt-dlp/yt-dlp/blob/master/supportedsites.md).

Under the hood, the app runs [yt-dlp](https://github.com/yt-dlp/yt-dlp) and ffmpeg on the phone through
[youtubedl-android](https://github.com/JunkFood02/youtubedl-android). It needs no server.

## Features

- **Paste or share a link**: tap *Share → Media Downloader* in YouTube, Instagram, X and other apps.
- **Preview**: thumbnail, title, uploader and duration before you download.
- **Video**: pick the quality (Best, 4K, 1440p, 1080p, 720p, …, only those the post really has) and
  the container (**MP4**, **MKV** or **WebM**). Each quality shows an estimated size.
- **Audio only**: **MP3**, **M4A**, **Opus**, **FLAC** or **WAV**, at Best/320/256/192/128 kbps.
- **All formats**: choose any raw stream yt-dlp reports. Video-only streams are merged with the best audio.
- Optional metadata, cover-art thumbnail and English subtitle embedding.
- Parallel downloads with progress, speed, ETA and cancel.
- Download history with *Open*, *Share*, *Download again*.
- Files are saved to **Internal storage › Download › MediaDownloader**.
- **Update yt-dlp** from Settings when a site changes and links stop working.

## Project layout

```
lib/
  main.dart                    App shell, bottom navigation, share-intent handling
  models/media_info.dart       Parses yt-dlp `-J` JSON (title, formats, sizes)
  models/download_option.dart  Turns the user's choice into yt-dlp flags
  services/ytdlp_service.dart  MethodChannel / EventChannel wrapper
  services/download_manager.dart  Task list, progress events, persisted history
  screens/                     Home (link + preview), Downloads, Settings
  widgets/format_sheet.dart    Video / Audio / All-formats picker
android/app/src/main/kotlin/.../MainActivity.kt
                               Runs yt-dlp + ffmpeg, reports progress, saves to Downloads (MediaStore)
```

## Build

Requires the Flutter SDK (3.50+), Android SDK and JDK 17+.

```bash
cd media_downloader
flutter pub get
flutter test
flutter build apk --release --split-per-abi
```

Install `build/app/outputs/flutter-apk/app-arm64-v8a-release.apk` on most modern phones
(`app-armeabi-v7a-release.apk` on older 32-bit phones). A single APK for all ABIs is
`flutter build apk --release`, but it is much larger, since every ABI bundles its own Python and ffmpeg.

GitHub Actions (`.github/workflows/media-downloader-apk.yml`) builds the APKs on every push that
touches this folder. Download them from the run's **Artifacts**.

> The release build is signed with the debug key so it installs directly. Before publishing,
> add your own signing config in `android/app/build.gradle.kts`.

## Notes and limits

- Minimum Android version is 7.0 (API 24).
- Private or login-only posts (for example, private Instagram accounts) can't be downloaded.
- The first launch takes a few seconds while the bundled Python/yt-dlp unpacks.
- Only download content you own or have permission to save, and respect each platform's terms of service.
