import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'screens/downloads_screen.dart';
import 'screens/home_screen.dart';
import 'screens/settings_screen.dart';
import 'services/download_manager.dart';
import 'services/ytdlp_service.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const MediaDownloaderApp());
}

class MediaDownloaderApp extends StatelessWidget {
  const MediaDownloaderApp({super.key});

  @override
  Widget build(BuildContext context) {
    ThemeData theme(Brightness b) => ThemeData(
      colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFFE53935), brightness: b),
      useMaterial3: true,
      inputDecorationTheme: const InputDecorationTheme(border: OutlineInputBorder()),
    );
    return MaterialApp(
      title: 'Media Downloader',
      debugShowCheckedModeBanner: false,
      theme: theme(Brightness.light),
      darkTheme: theme(Brightness.dark),
      home: const AppShell(),
    );
  }
}

class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  final _homeKey = GlobalKey<HomeScreenState>();
  final _manager = DownloadManager.instance;
  int _tab = 0;
  StreamSubscription<String>? _sharedSub;

  @override
  void initState() {
    super.initState();
    _manager.load();
    // Unpacks yt-dlp in the background so the first link loads faster.
    YtDlpService.instance.init().catchError((_) => '');
    _sharedSub = _manager.sharedLinks.listen(_openSharedText);
    YtDlpService.instance.getSharedText().then((text) {
      if (text != null) _openSharedText(text);
    });
  }

  @override
  void dispose() {
    _sharedSub?.cancel();
    super.dispose();
  }

  void _openSharedText(String text) {
    final url = extractUrl(text);
    if (url == null) return;
    _openUrl(url);
  }

  void _openUrl(String url) {
    setState(() => _tab = 0);
    WidgetsBinding.instance.addPostFrameCallback((_) => _homeKey.currentState?.loadUrl(url));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_tab == 0 ? 'Media Downloader' : 'Downloads'),
        actions: [
          IconButton(
            tooltip: 'Settings',
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SettingsScreen())),
          ),
        ],
      ),
      body: IndexedStack(
        index: _tab,
        children: [
          HomeScreen(key: _homeKey, onDownloadStarted: () => setState(() => _tab = 1)),
          DownloadsScreen(onRetry: _openUrl),
        ],
      ),
      bottomNavigationBar: ListenableBuilder(
        listenable: _manager,
        builder: (context, _) => NavigationBar(
          selectedIndex: _tab,
          onDestinationSelected: (i) => setState(() => _tab = i),
          destinations: [
            const NavigationDestination(icon: Icon(Icons.link), label: 'Download'),
            NavigationDestination(
              icon: Badge(
                isLabelVisible: _manager.activeCount > 0,
                label: Text('${_manager.activeCount}'),
                child: const Icon(Icons.download_outlined),
              ),
              selectedIcon: const Icon(Icons.download),
              label: 'Downloads',
            ),
          ],
        ),
      ),
    );
  }
}
