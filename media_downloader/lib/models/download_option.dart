import 'media_info.dart';

enum DownloadKind { video, audio, custom }

const videoContainers = ['mp4', 'mkv', 'webm'];
const audioFormats = ['mp3', 'm4a', 'opus', 'flac', 'wav'];
const lossyAudio = {'mp3', 'm4a', 'opus'};
const audioBitrates = ['best', '320', '256', '192', '128'];

/// What the user picked in the format sheet; turns into yt-dlp options.
class DownloadOption {
  final DownloadKind kind;

  /// Video: max height, null = best available.
  final int? maxHeight;
  final String container;

  /// Audio-only.
  final String audioFormat;
  final String audioBitrate;

  /// Custom: a specific yt-dlp format.
  final MediaFormat? format;

  final bool embedMetadata;
  final bool embedThumbnail;
  final bool embedSubtitles;

  const DownloadOption({
    required this.kind,
    this.maxHeight,
    this.container = 'mp4',
    this.audioFormat = 'mp3',
    this.audioBitrate = 'best',
    this.format,
    this.embedMetadata = true,
    this.embedThumbnail = false,
    this.embedSubtitles = false,
  });

  String get label {
    switch (kind) {
      case DownloadKind.video:
        return '${container.toUpperCase()} · ${maxHeight == null ? 'Best' : '${maxHeight}p'}';
      case DownloadKind.audio:
        final q = lossyAudio.contains(audioFormat) && audioBitrate != 'best' ? ' · ${audioBitrate}k' : '';
        return '${audioFormat.toUpperCase()}$q (audio)';
      case DownloadKind.custom:
        final f = format!;
        return '${f.ext.toUpperCase()} · ${f.resolutionLabel} · #${f.formatId}';
    }
  }

  bool get thumbnailSupported {
    switch (kind) {
      case DownloadKind.video:
        return container != 'webm';
      case DownloadKind.audio:
        return audioFormat != 'wav';
      case DownloadKind.custom:
        return false;
    }
  }

  /// Options passed to yt-dlp as [[flag], [flag, value], ...].
  List<List<String>> toYtDlpOptions() {
    final opts = <List<String>>[];
    switch (kind) {
      case DownloadKind.video:
        final h = maxHeight;
        final hf = h == null ? '' : '[height<=$h]';
        if (container == 'webm') {
          opts.add(['-f', 'bv*$hf[ext=webm]+ba[ext=webm]/b$hf[ext=webm]/bv*$hf+ba/b$hf/bv*+ba/b']);
          opts.add(['--merge-output-format', 'webm/mkv']);
        } else {
          opts.add(['-f', 'bv*$hf+ba/b$hf/bv*+ba/b']);
          if (container == 'mp4') {
            // Prefer H.264/AAC so the file plays everywhere, without giving up resolution.
            opts.add(['-S', 'res,vcodec:h264,acodec:m4a']);
          }
          opts.add(['--merge-output-format', container]);
          opts.add(['--remux-video', container]);
        }
        if (embedSubtitles && container != 'webm') {
          opts.add(['--embed-subs']);
          opts.add(['--sub-langs', 'en.*,-live_chat']);
        }
        break;
      case DownloadKind.audio:
        opts.add(['-f', audioFormat == 'm4a' ? 'ba[ext=m4a]/ba/b' : 'ba/b']);
        opts.add(['-x']);
        opts.add(['--audio-format', audioFormat]);
        opts.add([
          '--audio-quality',
          audioBitrate == 'best' || !lossyAudio.contains(audioFormat) ? '0' : '${audioBitrate}K',
        ]);
        break;
      case DownloadKind.custom:
        final f = format!;
        opts.add(['-f', f.isVideoOnly ? '${f.formatId}+ba/${f.formatId}' : f.formatId]);
        if (f.isVideoOnly) opts.add(['--merge-output-format', 'mp4/mkv']);
        break;
    }
    if (embedMetadata) opts.add(['--embed-metadata']);
    if (embedThumbnail && thumbnailSupported) {
      opts.add(['--embed-thumbnail']);
      opts.add(['--convert-thumbnails', 'jpg']);
    }
    return opts;
  }
}
