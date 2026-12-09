import 'package:flutter/services.dart';

import '../models/media_info.dart';

/// Thin wrapper over the Kotlin side (MainActivity.kt), which runs yt-dlp + ffmpeg.
class YtDlpService {
  YtDlpService._();
  static final YtDlpService instance = YtDlpService._();

  static const _method = MethodChannel('media_downloader/ytdlp');
  static const _events = EventChannel('media_downloader/events');

  Stream<Map<String, dynamic>>? _eventStream;

  Stream<Map<String, dynamic>> get events =>
      _eventStream ??= _events.receiveBroadcastStream().map((e) => Map<String, dynamic>.from(e as Map));

  /// Extracts the bundled Python/yt-dlp on first run (can take a few seconds).
  Future<String> init() async {
    final res = await _method.invokeMapMethod<String, dynamic>('init');
    return res?['version']?.toString() ?? 'unknown';
  }

  Future<MediaInfo> getInfo(String url) async {
    final raw = await _method.invokeMethod<String>('getInfo', {'url': url});
    if (raw == null || raw.trim().isEmpty) {
      throw PlatformException(code: 'empty', message: 'No information returned for this link');
    }
    return MediaInfo.fromJsonString(raw, url);
  }

  Future<void> download({required String taskId, required String url, required List<List<String>> options}) =>
      _method.invokeMethod('download', {'taskId': taskId, 'url': url, 'options': options});

  Future<void> cancel(String taskId) => _method.invokeMethod('cancel', {'taskId': taskId});

  /// Updates yt-dlp in place. Sites change often, so this fixes most "unable to extract" errors.
  Future<({String status, String version})> update() async {
    final res = await _method.invokeMapMethod<String, dynamic>('update');
    return (status: res?['status']?.toString() ?? 'UNKNOWN', version: res?['version']?.toString() ?? 'unknown');
  }

  Future<String?> getSharedText() => _method.invokeMethod<String>('getSharedText');

  Future<void> openFile(String uri, String mime) => _method.invokeMethod('openFile', {'uri': uri, 'mime': mime});

  Future<void> shareFile(String uri, String mime) => _method.invokeMethod('shareFile', {'uri': uri, 'mime': mime});
}

/// Pulls the first http(s) URL out of shared text such as "Check this out https://...".
String? extractUrl(String? text) {
  if (text == null) return null;
  final m = RegExp(r'https?://[^\s<>"]+').firstMatch(text);
  return m?.group(0);
}
