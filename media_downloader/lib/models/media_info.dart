import 'dart:convert';

/// One downloadable stream reported by yt-dlp (`formats[]` in `-J` output).
class MediaFormat {
  final String formatId;
  final String ext;
  final int? width;
  final int? height;
  final double? fps;
  final String? vcodec;
  final String? acodec;
  final int? fileSize;
  final double? tbr;
  final double? abr;
  final String? note;

  const MediaFormat({
    required this.formatId,
    required this.ext,
    this.width,
    this.height,
    this.fps,
    this.vcodec,
    this.acodec,
    this.fileSize,
    this.tbr,
    this.abr,
    this.note,
  });

  factory MediaFormat.fromJson(Map<String, dynamic> j) => MediaFormat(
    formatId: '${j['format_id']}',
    ext: (j['ext'] ?? '?').toString(),
    width: _toInt(j['width']),
    height: _toInt(j['height']),
    fps: _toDouble(j['fps']),
    vcodec: j['vcodec']?.toString(),
    acodec: j['acodec']?.toString(),
    fileSize: _toInt(j['filesize']) ?? _toInt(j['filesize_approx']),
    tbr: _toDouble(j['tbr']),
    abr: _toDouble(j['abr']),
    note: j['format_note']?.toString(),
  );

  /// yt-dlp uses the literal string "none" for a missing stream; null means unknown.
  bool get hasVideo => vcodec != 'none' && (vcodec != null || height != null);
  bool get hasAudio => acodec != 'none' && (acodec != null || !hasVideo);
  bool get isVideoOnly => hasVideo && acodec == 'none';
  bool get isAudioOnly => !hasVideo && hasAudio;

  /// Storyboards / thumbnails show up as formats with ext "mhtml".
  bool get isUsable => ext != 'mhtml' && (hasVideo || hasAudio);

  String get resolutionLabel {
    if (!hasVideo) return 'audio';
    if (height != null) return '${height}p${fps != null && fps! > 30 ? fps!.round() : ''}';
    if (width != null) return '${width}w';
    return 'video';
  }

  String get codecLabel {
    final parts = <String>[];
    if (hasVideo && vcodec != null) parts.add(_shortCodec(vcodec!));
    if (hasAudio && acodec != null) parts.add(_shortCodec(acodec!));
    return parts.join(' + ');
  }

  static String _shortCodec(String c) => c.split('.').first;
}

class MediaInfo {
  final String id;
  final String title;
  final String url;
  final String? thumbnail;
  final String? uploader;
  final String? extractor;
  final double? duration;
  final List<MediaFormat> formats;

  const MediaInfo({
    required this.id,
    required this.title,
    required this.url,
    this.thumbnail,
    this.uploader,
    this.extractor,
    this.duration,
    required this.formats,
  });

  factory MediaInfo.fromJsonString(String raw, String originalUrl) {
    final j = jsonDecode(raw) as Map<String, dynamic>;
    final formats = <MediaFormat>[];
    final rawFormats = j['formats'];
    if (rawFormats is List) {
      for (final f in rawFormats) {
        if (f is Map<String, dynamic>) {
          final fmt = MediaFormat.fromJson(f);
          if (fmt.isUsable) formats.add(fmt);
        }
      }
    } else if (j['url'] != null) {
      // Single-format extractors put the stream at the top level.
      formats.add(MediaFormat.fromJson(j));
    }
    return MediaInfo(
      id: '${j['id'] ?? ''}',
      title: (j['title'] ?? j['fulltitle'] ?? 'Untitled').toString(),
      url: (j['webpage_url'] ?? originalUrl).toString(),
      thumbnail: j['thumbnail']?.toString(),
      uploader: (j['uploader'] ?? j['channel'] ?? j['uploader_id'])?.toString(),
      extractor: (j['extractor_key'] ?? j['extractor'])?.toString(),
      duration: _toDouble(j['duration']),
      formats: formats,
    );
  }

  /// Distinct video heights, highest first.
  List<int> get availableHeights {
    final hs = formats.where((f) => f.hasVideo && f.height != null).map((f) => f.height!).toSet().toList();
    hs.sort((a, b) => b.compareTo(a));
    return hs;
  }

  bool get hasVideo => formats.isEmpty || formats.any((f) => f.hasVideo);

  /// Rough size estimate of "best video <= height + best audio".
  int? estimateVideoSize(int? maxHeight) {
    final videos = formats.where((f) => f.hasVideo && (maxHeight == null || (f.height ?? 0) <= maxHeight)).toList()
      ..sort((a, b) {
        final h = (b.height ?? 0).compareTo(a.height ?? 0);
        return h != 0 ? h : (b.tbr ?? 0).compareTo(a.tbr ?? 0);
      });
    if (videos.isEmpty || videos.first.fileSize == null) return null;
    final v = videos.first;
    if (!v.isVideoOnly) return v.fileSize;
    final audio = bestAudio;
    return v.fileSize! + (audio?.fileSize ?? 0);
  }

  MediaFormat? get bestAudio {
    final audios = formats.where((f) => f.isAudioOnly).toList()
      ..sort((a, b) => (b.abr ?? b.tbr ?? 0).compareTo(a.abr ?? a.tbr ?? 0));
    return audios.isEmpty ? null : audios.first;
  }

  String get durationLabel => formatDuration(duration);
}

String formatDuration(double? seconds) {
  if (seconds == null) return '';
  final s = seconds.round();
  final h = s ~/ 3600, m = (s % 3600) ~/ 60, sec = s % 60;
  String two(int n) => n.toString().padLeft(2, '0');
  return h > 0 ? '$h:${two(m)}:${two(sec)}' : '$m:${two(sec)}';
}

String formatBytes(num? bytes) {
  if (bytes == null || bytes <= 0) return '';
  const units = ['B', 'KB', 'MB', 'GB'];
  var size = bytes.toDouble();
  var i = 0;
  while (size >= 1024 && i < units.length - 1) {
    size /= 1024;
    i++;
  }
  return '${size.toStringAsFixed(size >= 100 || i == 0 ? 0 : 1)} ${units[i]}';
}

int? _toInt(dynamic v) => v is num ? v.toInt() : (v is String ? int.tryParse(v) : null);
double? _toDouble(dynamic v) => v is num ? v.toDouble() : (v is String ? double.tryParse(v) : null);
