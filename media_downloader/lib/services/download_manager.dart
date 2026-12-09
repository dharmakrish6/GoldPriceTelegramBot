import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/download_option.dart';
import 'ytdlp_service.dart';

enum TaskStatus { running, done, error, cancelled }

class SavedFile {
  final String name;
  final String uri;
  final String mime;
  final int size;

  const SavedFile({required this.name, required this.uri, required this.mime, required this.size});

  factory SavedFile.fromMap(Map m) => SavedFile(
    name: '${m['name']}',
    uri: '${m['uri']}',
    mime: '${m['mime'] ?? '*/*'}',
    size: (m['size'] as num?)?.toInt() ?? 0,
  );

  Map<String, dynamic> toJson() => {'name': name, 'uri': uri, 'mime': mime, 'size': size};
}

class DownloadTask {
  final String id;
  final String url;
  final String title;
  final String? thumbnail;
  final String? source;
  final String optionLabel;
  final DateTime createdAt;

  TaskStatus status;
  double progress; // 0..100
  int eta; // seconds
  String statusLine;
  String? error;
  List<SavedFile> files;

  DownloadTask({
    required this.id,
    required this.url,
    required this.title,
    required this.optionLabel,
    this.thumbnail,
    this.source,
    DateTime? createdAt,
    this.status = TaskStatus.running,
    this.progress = 0,
    this.eta = -1,
    this.statusLine = 'Starting…',
    this.error,
    this.files = const [],
  }) : createdAt = createdAt ?? DateTime.now();

  factory DownloadTask.fromJson(Map<String, dynamic> j) => DownloadTask(
    id: j['id'],
    url: j['url'],
    title: j['title'],
    thumbnail: j['thumbnail'],
    source: j['source'],
    optionLabel: j['optionLabel'] ?? '',
    createdAt: DateTime.tryParse(j['createdAt'] ?? ''),
    status: TaskStatus.values.byName(j['status'] ?? 'error'),
    progress: (j['progress'] as num?)?.toDouble() ?? 0,
    error: j['error'],
    statusLine: '',
    files: ((j['files'] as List?) ?? []).map((f) => SavedFile.fromMap(f as Map)).toList(),
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'url': url,
    'title': title,
    'thumbnail': thumbnail,
    'source': source,
    'optionLabel': optionLabel,
    'createdAt': createdAt.toIso8601String(),
    'status': status.name,
    'progress': progress,
    'error': error,
    'files': files.map((f) => f.toJson()).toList(),
  };
}

/// Keeps the list of downloads, reacts to native events and persists history.
class DownloadManager extends ChangeNotifier {
  DownloadManager._();
  static final DownloadManager instance = DownloadManager._();

  static const _prefsKey = 'download_history_v1';
  static const _maxHistory = 200;

  final List<DownloadTask> tasks = [];
  final _sharedController = StreamController<String>.broadcast();
  StreamSubscription? _sub;

  /// Links shared into the app while it is already open.
  Stream<String> get sharedLinks => _sharedController.stream;

  int get activeCount => tasks.where((t) => t.status == TaskStatus.running).length;

  Future<void> load() async {
    _sub ??= YtDlpService.instance.events.listen(_onEvent);
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_prefsKey);
    if (raw != null) {
      try {
        final list = (jsonDecode(raw) as List).cast<Map<String, dynamic>>();
        tasks
          ..clear()
          ..addAll(list.map(DownloadTask.fromJson));
      } catch (_) {
        // Corrupt history; start fresh.
      }
    }
    notifyListeners();
  }

  Future<DownloadTask> start({
    required String url,
    required String title,
    required DownloadOption option,
    String? thumbnail,
    String? source,
  }) async {
    final task = DownloadTask(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      url: url,
      title: title,
      thumbnail: thumbnail,
      source: source,
      optionLabel: option.label,
    );
    tasks.insert(0, task);
    notifyListeners();
    try {
      await YtDlpService.instance.download(taskId: task.id, url: url, options: option.toYtDlpOptions());
    } catch (e) {
      task
        ..status = TaskStatus.error
        ..error = '$e';
      _persist();
      notifyListeners();
    }
    return task;
  }

  Future<void> cancel(DownloadTask task) => YtDlpService.instance.cancel(task.id);

  void remove(DownloadTask task) {
    tasks.remove(task);
    _persist();
    notifyListeners();
  }

  void clearFinished() {
    tasks.removeWhere((t) => t.status != TaskStatus.running);
    _persist();
    notifyListeners();
  }

  void _onEvent(Map<String, dynamic> e) {
    final type = e['type'];
    if (type == 'shared') {
      final text = e['text']?.toString();
      if (text != null) _sharedController.add(text);
      return;
    }
    final id = e['taskId']?.toString();
    final task = tasks.where((t) => t.id == id).firstOrNull;
    if (task == null) return;

    switch (type) {
      case 'progress':
        final p = (e['progress'] as num?)?.toDouble() ?? 0;
        if (p >= 0) task.progress = p.clamp(0, 100).toDouble();
        task.eta = (e['eta'] as num?)?.toInt() ?? -1;
        final line = e['line']?.toString() ?? '';
        if (line.isNotEmpty) task.statusLine = _prettyLine(line);
        break;
      case 'done':
        task
          ..status = TaskStatus.done
          ..progress = 100
          ..files = ((e['files'] as List?) ?? []).map((f) => SavedFile.fromMap(f as Map)).toList();
        _persist();
        break;
      case 'error':
        task
          ..status = TaskStatus.error
          ..error = e['message']?.toString() ?? 'Download failed';
        _persist();
        break;
      case 'cancelled':
        task.status = TaskStatus.cancelled;
        _persist();
        break;
    }
    notifyListeners();
  }

  /// Turns yt-dlp's "[download]  42.0% of 10.00MiB at 1.2MiB/s ETA 00:05" into something shorter.
  String _prettyLine(String line) {
    final l = line.trim();
    if (l.startsWith('[Merger]')) return 'Merging audio and video…';
    if (l.startsWith('[ExtractAudio]')) return 'Converting audio…';
    if (l.startsWith('[VideoRemuxer]') || l.startsWith('[VideoConvertor]')) return 'Converting video…';
    if (l.startsWith('[EmbedThumbnail]')) return 'Embedding thumbnail…';
    if (l.startsWith('[Metadata]')) return 'Writing metadata…';
    final m = RegExp(r'of\s+~?\s*([\d.]+\s*\w+)(?:\s+at\s+([\d.]+\s*\S+))?').firstMatch(l);
    if (l.startsWith('[download]') && m != null) {
      final speed = m.group(2);
      return speed == null || speed.contains('Unknown') ? m.group(1)! : '${m.group(1)} · $speed';
    }
    return l.length > 80 ? '${l.substring(0, 80)}…' : l;
  }

  Future<void> _persist() async {
    final finished = tasks.where((t) => t.status != TaskStatus.running).take(_maxHistory).toList();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefsKey, jsonEncode(finished.map((t) => t.toJson()).toList()));
  }
}
