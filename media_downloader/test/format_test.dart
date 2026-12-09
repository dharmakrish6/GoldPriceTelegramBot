import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:media_downloader/models/download_option.dart';
import 'package:media_downloader/models/media_info.dart';
import 'package:media_downloader/services/ytdlp_service.dart';

void main() {
  final sample = jsonEncode({
    'id': 'abc123',
    'title': 'Sample clip',
    'webpage_url': 'https://www.youtube.com/watch?v=abc123',
    'extractor_key': 'Youtube',
    'uploader': 'Someone',
    'duration': 125,
    'thumbnail': 'https://i.ytimg.com/vi/abc123/hq.jpg',
    'formats': [
      {'format_id': 'sb0', 'ext': 'mhtml', 'vcodec': 'none', 'acodec': 'none'},
      {'format_id': '140', 'ext': 'm4a', 'vcodec': 'none', 'acodec': 'mp4a.40.2', 'abr': 129.5, 'filesize': 2000000},
      {'format_id': '251', 'ext': 'webm', 'vcodec': 'none', 'acodec': 'opus', 'abr': 140.0, 'filesize': 2100000},
      {
        'format_id': '137',
        'ext': 'mp4',
        'vcodec': 'avc1.640028',
        'acodec': 'none',
        'height': 1080,
        'width': 1920,
        'filesize': 30000000,
      },
      {
        'format_id': '136',
        'ext': 'mp4',
        'vcodec': 'avc1.4d401f',
        'acodec': 'none',
        'height': 720,
        'width': 1280,
        'filesize': 15000000,
      },
      {
        'format_id': '18',
        'ext': 'mp4',
        'vcodec': 'avc1.42001E',
        'acodec': 'mp4a.40.2',
        'height': 360,
        'width': 640,
        'filesize': 5000000,
      },
    ],
  });

  group('MediaInfo', () {
    final info = MediaInfo.fromJsonString(sample, 'https://youtu.be/abc123');

    test('parses metadata and drops storyboards', () {
      expect(info.title, 'Sample clip');
      expect(info.extractor, 'Youtube');
      expect(info.durationLabel, '2:05');
      expect(info.formats.map((f) => f.formatId), isNot(contains('sb0')));
      expect(info.formats, hasLength(5));
    });

    test('lists heights highest first', () {
      expect(info.availableHeights, [1080, 720, 360]);
    });

    test('classifies streams', () {
      final byId = {for (final f in info.formats) f.formatId: f};
      expect(byId['140']!.isAudioOnly, isTrue);
      expect(byId['137']!.isVideoOnly, isTrue);
      expect(byId['18']!.hasVideo && byId['18']!.hasAudio, isTrue);
    });

    test('estimates size as video + best audio', () {
      expect(info.estimateVideoSize(720), 15000000 + 2100000);
      expect(info.estimateVideoSize(360), 5000000);
    });
  });

  group('DownloadOption', () {
    test('video mp4 limited to 720p', () {
      final opts = const DownloadOption(kind: DownloadKind.video, maxHeight: 720, container: 'mp4').toYtDlpOptions();
      expect(opts, contains(equals(['-f', 'bv*[height<=720]+ba/b[height<=720]/bv*+ba/b'])));
      expect(opts, contains(equals(['--merge-output-format', 'mp4'])));
      expect(opts, contains(equals(['--embed-metadata'])));
    });

    test('audio mp3 at 192k', () {
      final opts = const DownloadOption(
        kind: DownloadKind.audio,
        audioFormat: 'mp3',
        audioBitrate: '192',
      ).toYtDlpOptions();
      expect(
        opts,
        containsAll([
          ['-x'],
          ['--audio-format', 'mp3'],
          ['--audio-quality', '192K'],
        ]),
      );
    });

    test('lossless audio ignores bitrate', () {
      final opts = const DownloadOption(
        kind: DownloadKind.audio,
        audioFormat: 'flac',
        audioBitrate: '128',
      ).toYtDlpOptions();
      expect(opts, contains(equals(['--audio-quality', '0'])));
    });

    test('video-only custom format is merged with best audio', () {
      const f = MediaFormat(formatId: '137', ext: 'mp4', vcodec: 'avc1', acodec: 'none', height: 1080);
      final opts = const DownloadOption(kind: DownloadKind.custom, format: f).toYtDlpOptions();
      expect(opts.first, ['-f', '137+ba/137']);
    });

    test('thumbnail not embedded in webm', () {
      final opts = const DownloadOption(
        kind: DownloadKind.video,
        container: 'webm',
        embedThumbnail: true,
      ).toYtDlpOptions();
      expect(opts, isNot(contains(equals(['--embed-thumbnail']))));
    });
  });

  test('extractUrl finds link in share text', () {
    expect(
      extractUrl('Watch this! https://www.instagram.com/reel/XYZ/?igsh=1 so cool'),
      'https://www.instagram.com/reel/XYZ/?igsh=1',
    );
    expect(extractUrl('no link'), isNull);
  });
}
