import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../models/download_option.dart';
import '../models/media_info.dart';
import '../services/download_manager.dart';
import '../services/ytdlp_service.dart';
import '../widgets/format_sheet.dart';

class HomeScreen extends StatefulWidget {
  final VoidCallback onDownloadStarted;

  const HomeScreen({super.key, required this.onDownloadStarted});

  @override
  State<HomeScreen> createState() => HomeScreenState();
}

class HomeScreenState extends State<HomeScreen> {
  final _controller = TextEditingController();
  bool _loading = false;
  String? _error;
  MediaInfo? _info;

  static const _platforms = [
    ('YouTube', Icons.smart_display, Color(0xFFFF0000)),
    ('Instagram', Icons.camera_alt, Color(0xFFC13584)),
    ('X / Twitter', Icons.alternate_email, Color(0xFF1D9BF0)),
    ('TikTok', Icons.music_note, Color(0xFF25F4EE)),
    ('Facebook', Icons.facebook, Color(0xFF1877F2)),
    ('Reddit', Icons.forum, Color(0xFFFF4500)),
    ('Vimeo', Icons.videocam, Color(0xFF1AB7EA)),
    ('SoundCloud', Icons.graphic_eq, Color(0xFFFF5500)),
  ];

  /// Called when a link is shared into the app or a download is retried.
  void loadUrl(String url) {
    _controller.text = url;
    _fetch();
  }

  Future<void> _paste() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final url = extractUrl(data?.text) ?? data?.text?.trim();
    if (url == null || url.isEmpty) {
      _snack('Clipboard has no link');
      return;
    }
    _controller.text = url;
    _fetch();
  }

  Future<void> _fetch() async {
    final url = extractUrl(_controller.text) ?? _controller.text.trim();
    if (url.isEmpty) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _loading = true;
      _error = null;
      _info = null;
    });
    try {
      final info = await YtDlpService.instance.getInfo(url);
      if (!mounted) return;
      setState(() => _info = info);
    } on PlatformException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message ?? e.code);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _choose(DownloadKind kind) async {
    final info = _info;
    if (info == null) return;
    final option = await showFormatSheet(context, info, initialKind: kind);
    if (option == null || !mounted) return;
    await DownloadManager.instance.start(
      url: info.url,
      title: info.title,
      thumbnail: info.thumbnail,
      source: info.extractor,
      option: option,
    );
    _snack('Download started: ${option.label}');
    widget.onDownloadStarted();
  }

  void _snack(String msg) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        TextField(
          controller: _controller,
          keyboardType: TextInputType.url,
          textInputAction: TextInputAction.go,
          onSubmitted: (_) => _fetch(),
          decoration: InputDecoration(
            labelText: 'Paste a video link',
            hintText: 'https://youtube.com/watch?v=…',
            prefixIcon: const Icon(Icons.link),
            suffixIcon: IconButton(
              tooltip: 'Clear',
              icon: const Icon(Icons.clear),
              onPressed: () => setState(() {
                _controller.clear();
                _info = null;
                _error = null;
              }),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _loading ? null : _paste,
                icon: const Icon(Icons.content_paste),
                label: const Text('Paste'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: FilledButton.icon(
                onPressed: _loading ? null : _fetch,
                icon: const Icon(Icons.search),
                label: const Text('Fetch'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),
        if (_loading)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 32),
            child: Column(children: [CircularProgressIndicator(), SizedBox(height: 12), Text('Reading link…')]),
          ),
        if (_error != null) _ErrorCard(message: _error!, onRetry: _fetch),
        if (_info != null) _InfoCard(info: _info!, onChoose: _choose),
        if (_info == null && !_loading && _error == null) ...[
          Text('Works with', style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final (name, icon, color) in _platforms)
                Chip(
                  avatar: Icon(icon, color: color, size: 18),
                  label: Text(name),
                ),
              const Chip(avatar: Icon(Icons.public, size: 18), label: Text('+1000 more')),
            ],
          ),
          const SizedBox(height: 24),
          Card(
            color: scheme.surfaceContainerHighest,
            child: const Padding(
              padding: EdgeInsets.all(16),
              child: Text(
                'Tip: in YouTube, Instagram or X tap Share → Media Downloader to open a link here directly.\n\n'
                'Only download content you own or have permission to save.',
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _InfoCard extends StatelessWidget {
  final MediaInfo info;
  final ValueChanged<DownloadKind> onChoose;

  const _InfoCard({required this.info, required this.onChoose});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final subtitle = [
      info.extractor,
      info.uploader,
      info.durationLabel,
    ].where((s) => s != null && s.isNotEmpty).join(' · ');
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (info.thumbnail != null)
            AspectRatio(
              aspectRatio: 16 / 9,
              child: Image.network(
                info.thumbnail!,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => const ColoredBox(color: Colors.black12, child: Icon(Icons.movie, size: 48)),
              ),
            ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(info.title, style: text.titleMedium, maxLines: 3, overflow: TextOverflow.ellipsis),
                if (subtitle.isNotEmpty) ...[const SizedBox(height: 4), Text(subtitle, style: text.bodySmall)],
                const SizedBox(height: 16),
                Row(
                  children: [
                    if (info.hasVideo) ...[
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: () => onChoose(DownloadKind.video),
                          icon: const Icon(Icons.movie_outlined),
                          label: const Text('Video'),
                        ),
                      ),
                      const SizedBox(width: 12),
                    ],
                    Expanded(
                      child: FilledButton.tonalIcon(
                        onPressed: () => onChoose(DownloadKind.audio),
                        icon: const Icon(Icons.music_note_outlined),
                        label: const Text('Audio only'),
                      ),
                    ),
                  ],
                ),
                if (info.formats.isNotEmpty)
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: () => onChoose(DownloadKind.custom),
                      child: Text('All formats (${info.formats.length})'),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ErrorCard extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const _ErrorCard({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final needsLogin = RegExp(r'login|log in|sign in|private|cookies', caseSensitive: false).hasMatch(message);
    return Card(
      color: scheme.errorContainer,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.error_outline, color: scheme.onErrorContainer),
                const SizedBox(width: 8),
                Text(
                  "Couldn't read this link",
                  style: TextStyle(color: scheme.onErrorContainer, fontWeight: FontWeight.bold),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(message, style: TextStyle(color: scheme.onErrorContainer)),
            const SizedBox(height: 8),
            Text(
              needsLogin
                  ? 'This post looks private or needs a login. Only public posts can be downloaded.'
                  : 'If a site recently changed, updating yt-dlp in Settings usually fixes it.',
              style: TextStyle(color: scheme.onErrorContainer),
            ),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(onPressed: onRetry, child: const Text('Try again')),
            ),
          ],
        ),
      ),
    );
  }
}
