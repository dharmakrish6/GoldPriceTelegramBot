import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../services/ytdlp_service.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  String? _version;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _loadVersion();
  }

  Future<void> _loadVersion() async {
    setState(() => _busy = true);
    try {
      final v = await YtDlpService.instance.init();
      if (mounted) setState(() => _version = v);
    } on PlatformException catch (e) {
      if (mounted) setState(() => _version = 'error: ${e.message}');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _update() async {
    setState(() => _busy = true);
    try {
      final r = await YtDlpService.instance.update();
      if (!mounted) return;
      setState(() => _version = r.version);
      final msg = r.status == 'ALREADY_UP_TO_DATE' ? 'yt-dlp is already up to date' : 'yt-dlp updated to ${r.version}';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    } on PlatformException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Update failed: ${e.message}')));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        children: [
          ListTile(
            leading: const Icon(Icons.extension_outlined),
            title: const Text('yt-dlp engine'),
            subtitle: Text(_version ?? 'Loading…'),
            trailing: _busy
                ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2))
                : FilledButton.tonal(onPressed: _update, child: const Text('Update')),
          ),
          const ListTile(
            leading: Icon(Icons.info_outline),
            subtitle: Text(
              'Sites like YouTube and Instagram change often. If a link stops working, tap Update to get the latest extractors.',
            ),
          ),
          const Divider(),
          const ListTile(
            leading: Icon(Icons.folder_outlined),
            title: Text('Save location'),
            subtitle: Text('Internal storage › Download › MediaDownloader'),
          ),
          const ListTile(
            leading: Icon(Icons.public),
            title: Text('Supported sites'),
            subtitle: Text(
              'YouTube, Instagram, X/Twitter, TikTok, Facebook, Reddit, Vimeo, SoundCloud, Dailymotion, Twitch clips and 1000+ more.',
            ),
          ),
          const Divider(),
          const ListTile(
            leading: Icon(Icons.gavel_outlined),
            title: Text('Use responsibly'),
            subtitle: Text(
              'Only download media you own, that is freely licensed, or that you have permission to save. Respect each platform\'s terms of service and copyright law.',
            ),
          ),
        ],
      ),
    );
  }
}
