import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../models/media_info.dart';
import '../services/download_manager.dart';
import '../services/ytdlp_service.dart';

class DownloadsScreen extends StatelessWidget {
  final ValueChanged<String> onRetry;

  const DownloadsScreen({super.key, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    final manager = DownloadManager.instance;
    return ListenableBuilder(
      listenable: manager,
      builder: (context, _) {
        final tasks = manager.tasks;
        if (tasks.isEmpty) {
          return const Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [Icon(Icons.download_outlined, size: 64), SizedBox(height: 12), Text('No downloads yet')],
            ),
          );
        }
        final hasFinished = tasks.any((t) => t.status != TaskStatus.running);
        return ListView.separated(
          padding: const EdgeInsets.symmetric(vertical: 8),
          itemCount: tasks.length + (hasFinished ? 1 : 0),
          separatorBuilder: (_, _) => const Divider(height: 1),
          itemBuilder: (context, i) {
            if (i == tasks.length) {
              return Center(
                child: TextButton.icon(
                  onPressed: manager.clearFinished,
                  icon: const Icon(Icons.clear_all),
                  label: const Text('Clear finished'),
                ),
              );
            }
            return _TaskTile(task: tasks[i], onRetry: onRetry);
          },
        );
      },
    );
  }
}

class _TaskTile extends StatelessWidget {
  final DownloadTask task;
  final ValueChanged<String> onRetry;

  const _TaskTile({required this.task, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final manager = DownloadManager.instance;
    final file = task.files.isNotEmpty ? task.files.first : null;

    Widget statusLine;
    switch (task.status) {
      case TaskStatus.running:
        final eta = task.eta > 0 ? ' · ${formatDuration(task.eta.toDouble())} left' : '';
        statusLine = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 6),
            LinearProgressIndicator(value: task.progress > 0 ? task.progress / 100 : null),
            const SizedBox(height: 4),
            Text(
              '${task.progress.toStringAsFixed(0)}% · ${task.statusLine}$eta',
              style: text.bodySmall,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        );
      case TaskStatus.done:
        statusLine = Text(
          '${task.optionLabel}${file != null && file.size > 0 ? ' · ${formatBytes(file.size)}' : ''} · Saved to Downloads/MediaDownloader',
          style: text.bodySmall,
        );
      case TaskStatus.error:
        statusLine = Text(
          task.error ?? 'Failed',
          style: text.bodySmall?.copyWith(color: scheme.error),
          maxLines: 3,
          overflow: TextOverflow.ellipsis,
        );
      case TaskStatus.cancelled:
        statusLine = Text('Cancelled', style: text.bodySmall);
    }

    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      leading: ClipRRect(
        borderRadius: BorderRadius.circular(6),
        child: SizedBox(
          width: 72,
          height: 48,
          child: task.thumbnail != null
              ? Image.network(task.thumbnail!, fit: BoxFit.cover, errorBuilder: (_, _, _) => _placeholder(scheme))
              : _placeholder(scheme),
        ),
      ),
      title: Text(task.title, maxLines: 2, overflow: TextOverflow.ellipsis),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (task.status == TaskStatus.running) Text(task.optionLabel, style: text.labelSmall),
          statusLine,
        ],
      ),
      onTap: file != null ? () => _open(context, file) : null,
      trailing: switch (task.status) {
        TaskStatus.running => IconButton(
          tooltip: 'Cancel',
          icon: const Icon(Icons.close),
          onPressed: () => manager.cancel(task),
        ),
        _ => PopupMenuButton<String>(
          onSelected: (v) {
            switch (v) {
              case 'open':
                _open(context, file!);
              case 'share':
                YtDlpService.instance.shareFile(file!.uri, file.mime);
              case 'retry':
                onRetry(task.url);
              case 'copy':
                Clipboard.setData(ClipboardData(text: task.url));
              case 'remove':
                manager.remove(task);
            }
          },
          itemBuilder: (_) => [
            if (file != null) const PopupMenuItem(value: 'open', child: Text('Open')),
            if (file != null) const PopupMenuItem(value: 'share', child: Text('Share')),
            const PopupMenuItem(value: 'retry', child: Text('Download again')),
            const PopupMenuItem(value: 'copy', child: Text('Copy link')),
            const PopupMenuItem(value: 'remove', child: Text('Remove from list')),
          ],
        ),
      },
    );
  }

  Widget _placeholder(ColorScheme scheme) => ColoredBox(
    color: scheme.surfaceContainerHighest,
    child: Icon(task.optionLabel.contains('audio') ? Icons.music_note : Icons.movie, color: scheme.onSurfaceVariant),
  );

  Future<void> _open(BuildContext context, SavedFile file) async {
    try {
      await YtDlpService.instance.openFile(file.uri, file.mime);
    } on PlatformException catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not open file: ${e.message}')));
      }
    }
  }
}
