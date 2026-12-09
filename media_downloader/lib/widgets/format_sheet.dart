import 'package:material_ui/material_ui.dart';

import '../models/download_option.dart';
import '../models/media_info.dart';

/// Bottom sheet where the user picks Video / Audio only / a specific format.
Future<DownloadOption?> showFormatSheet(
  BuildContext context,
  MediaInfo info, {
  DownloadKind initialKind = DownloadKind.video,
}) {
  return showModalBottomSheet<DownloadOption>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.75,
      minChildSize: 0.4,
      maxChildSize: 0.95,
      builder: (context, scroll) => _FormatSheet(info: info, initialKind: initialKind, scrollController: scroll),
    ),
  );
}

class _FormatSheet extends StatefulWidget {
  final MediaInfo info;
  final DownloadKind initialKind;
  final ScrollController scrollController;

  const _FormatSheet({required this.info, required this.initialKind, required this.scrollController});

  @override
  State<_FormatSheet> createState() => _FormatSheetState();
}

class _FormatSheetState extends State<_FormatSheet> {
  late DownloadKind _kind = widget.info.hasVideo ? widget.initialKind : DownloadKind.audio;
  int? _height; // null = best
  String _container = 'mp4';
  String _audioFormat = 'mp3';
  String _bitrate = 'best';
  MediaFormat? _custom;
  bool _embedMetadata = true;
  bool _embedThumbnail = false;
  bool _embedSubs = false;

  DownloadOption get _option => DownloadOption(
    kind: _kind,
    maxHeight: _height,
    container: _container,
    audioFormat: _audioFormat,
    audioBitrate: _bitrate,
    format: _custom,
    embedMetadata: _embedMetadata,
    embedThumbnail: _embedThumbnail,
    embedSubtitles: _embedSubs,
  );

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final canDownload = _kind != DownloadKind.custom || _custom != null;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: SegmentedButton<DownloadKind>(
            segments: [
              if (widget.info.hasVideo)
                const ButtonSegment(value: DownloadKind.video, icon: Icon(Icons.movie_outlined), label: Text('Video')),
              const ButtonSegment(
                value: DownloadKind.audio,
                icon: Icon(Icons.music_note_outlined),
                label: Text('Audio'),
              ),
              const ButtonSegment(value: DownloadKind.custom, icon: Icon(Icons.tune), label: Text('Formats')),
            ],
            selected: {_kind},
            onSelectionChanged: (s) => setState(() => _kind = s.first),
          ),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: ListView(
            controller: widget.scrollController,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            children: [
              ...switch (_kind) {
                DownloadKind.video => _videoOptions(text),
                DownloadKind.audio => _audioOptions(text),
                DownloadKind.custom => _customOptions(text),
              },
              if (_kind != DownloadKind.custom) ...[
                const Divider(height: 32),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Embed title & artist metadata'),
                  value: _embedMetadata,
                  onChanged: (v) => setState(() => _embedMetadata = v),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Embed thumbnail as cover art'),
                  subtitle: _option.thumbnailSupported ? null : const Text('Not supported for this format'),
                  value: _embedThumbnail && _option.thumbnailSupported,
                  onChanged: _option.thumbnailSupported ? (v) => setState(() => _embedThumbnail = v) : null,
                ),
                if (_kind == DownloadKind.video)
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Embed English subtitles (if any)'),
                    value: _embedSubs && _container != 'webm',
                    onChanged: _container == 'webm' ? null : (v) => setState(() => _embedSubs = v),
                  ),
              ],
              const SizedBox(height: 16),
            ],
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: canDownload ? () => Navigator.pop(context, _option) : null,
                icon: const Icon(Icons.download),
                label: Text(canDownload ? 'Download ${_option.label}' : 'Pick a format'),
              ),
            ),
          ),
        ),
      ],
    );
  }

  List<Widget> _videoOptions(TextTheme text) {
    final heights = widget.info.availableHeights;
    String sizeFor(int? h) {
      final s = formatBytes(widget.info.estimateVideoSize(h));
      return s.isEmpty ? '' : ' · ~$s';
    }

    return [
      Text('Quality', style: text.titleSmall),
      const SizedBox(height: 8),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          ChoiceChip(
            label: Text('Best${sizeFor(null)}'),
            selected: _height == null,
            onSelected: (_) => setState(() => _height = null),
          ),
          for (final h in heights)
            ChoiceChip(
              label: Text('${_qualityName(h)}${sizeFor(h)}'),
              selected: _height == h,
              onSelected: (_) => setState(() => _height = h),
            ),
        ],
      ),
      const SizedBox(height: 20),
      Text('Format', style: text.titleSmall),
      const SizedBox(height: 8),
      Wrap(
        spacing: 8,
        children: [
          for (final c in videoContainers)
            ChoiceChip(
              label: Text(c.toUpperCase()),
              selected: _container == c,
              onSelected: (_) => setState(() => _container = c),
            ),
        ],
      ),
      const SizedBox(height: 8),
      Text(switch (_container) {
        'mp4' => 'MP4 plays on every phone and computer.',
        'mkv' => 'MKV keeps the original streams without conversion.',
        _ => 'WebM uses VP9/AV1 + Opus. Falls back to MKV if the site has no WebM streams.',
      }, style: text.bodySmall),
    ];
  }

  List<Widget> _audioOptions(TextTheme text) {
    final lossy = lossyAudio.contains(_audioFormat);
    return [
      Text('Audio format', style: text.titleSmall),
      const SizedBox(height: 8),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final f in audioFormats)
            ChoiceChip(
              label: Text(f.toUpperCase()),
              selected: _audioFormat == f,
              onSelected: (_) => setState(() => _audioFormat = f),
            ),
        ],
      ),
      const SizedBox(height: 20),
      Text('Bitrate', style: text.titleSmall),
      const SizedBox(height: 8),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final b in audioBitrates)
            ChoiceChip(
              label: Text(b == 'best' ? 'Best' : '$b kbps'),
              selected: lossy ? _bitrate == b : b == 'best',
              onSelected: lossy ? (_) => setState(() => _bitrate = b) : null,
            ),
        ],
      ),
      const SizedBox(height: 8),
      Text(
        lossy
            ? 'MP3 is the most compatible; M4A/Opus sound better at the same size.'
            : '${_audioFormat.toUpperCase()} is lossless (large files).',
        style: text.bodySmall,
      ),
      if (widget.info.bestAudio?.fileSize != null) ...[
        const SizedBox(height: 4),
        Text('Source audio: ~${formatBytes(widget.info.bestAudio!.fileSize)}', style: text.bodySmall),
      ],
    ];
  }

  List<Widget> _customOptions(TextTheme text) {
    final formats = [...widget.info.formats]
      ..sort((a, b) {
        final v = (b.hasVideo ? 1 : 0).compareTo(a.hasVideo ? 1 : 0);
        if (v != 0) return v;
        final h = (b.height ?? 0).compareTo(a.height ?? 0);
        return h != 0 ? h : (b.tbr ?? b.abr ?? 0).compareTo(a.tbr ?? a.abr ?? 0);
      });
    if (formats.isEmpty) return [const Text('This site did not list individual formats.')];
    return [
      Text('Video-only streams are merged with the best audio automatically.', style: text.bodySmall),
      const SizedBox(height: 8),
      RadioGroup<String>(
        groupValue: _custom?.formatId,
        onChanged: (id) => setState(() => _custom = formats.firstWhere((f) => f.formatId == id)),
        child: Column(
          children: [
            for (final f in formats)
              RadioListTile<String>(
                contentPadding: EdgeInsets.zero,
                value: f.formatId,
                secondary: Icon(
                  f.isAudioOnly ? Icons.music_note : (f.isVideoOnly ? Icons.videocam_off_outlined : Icons.movie),
                ),
                title: Text(
                  '${f.resolutionLabel} · ${f.ext.toUpperCase()}${f.fileSize != null ? ' · ${formatBytes(f.fileSize)}' : ''}',
                ),
                subtitle: Text(
                  [
                    if (f.codecLabel.isNotEmpty) f.codecLabel,
                    if (f.isVideoOnly) 'no audio',
                    if (f.abr != null && f.isAudioOnly) '${f.abr!.round()} kbps',
                    if (f.note != null && f.note!.isNotEmpty) f.note!,
                    '#${f.formatId}',
                  ].join(' · '),
                ),
              ),
          ],
        ),
      ),
    ];
  }

  static String _qualityName(int h) => switch (h) {
    >= 4320 => '8K',
    >= 2160 => '4K',
    >= 1440 => '1440p',
    _ => '${h}p',
  };
}
