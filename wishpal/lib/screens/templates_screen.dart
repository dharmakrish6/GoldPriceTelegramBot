import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/messages.dart';
import '../core/models.dart';
import '../data/store.dart';

class TemplatesScreen extends StatelessWidget {
  const TemplatesScreen({super.key});

  Future<void> _add(BuildContext context) async {
    final store = context.read<AppStore>();
    final ctrl = TextEditingController();
    var type = 'birthday';
    var lang = store.settings.lang;
    var tone = 'warm';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: const Text('New template'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              DropdownButtonFormField<String>(
                initialValue: type,
                decoration: const InputDecoration(labelText: 'For'),
                items: const [
                  DropdownMenuItem(value: 'birthday', child: Text('🎂 Birthdays')),
                  DropdownMenuItem(value: 'anniversary', child: Text('💐 Anniversaries')),
                  DropdownMenuItem(value: 'other', child: Text('📅 Other occasions')),
                  DropdownMenuItem(value: 'any', child: Text('Any')),
                ],
                onChanged: (v) => setState(() => type = v!),
              ),
              Row(children: [
                Expanded(
                  child: DropdownButtonFormField<String>(
                    initialValue: lang,
                    decoration: const InputDecoration(labelText: 'Language'),
                    items: [for (final e in languages.entries) DropdownMenuItem(value: e.key, child: Text(e.value))],
                    onChanged: (v) => setState(() => lang = v!),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: DropdownButtonFormField<String>(
                    initialValue: tone,
                    decoration: const InputDecoration(labelText: 'Tone'),
                    items: [for (final e in tones.entries) DropdownMenuItem(value: e.key, child: Text(e.value))],
                    onChanged: (v) => setState(() => tone = v!),
                  ),
                ),
              ]),
              const SizedBox(height: 12),
              TextField(
                controller: ctrl,
                minLines: 3,
                maxLines: 8,
                decoration: const InputDecoration(
                  border: OutlineInputBorder(),
                  hintText: 'Happy birthday {first}! 🎉',
                  helperText: placeholderHelp,
                  helperMaxLines: 3,
                ),
              ),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Add')),
          ],
        ),
      ),
    );
    if (ok == true && ctrl.text.trim().isNotEmpty) {
      await store.addCustomTemplate(
        WishTemplate(id: newId(), type: type, lang: lang, tone: tone, text: ctrl.text.trim(), custom: true),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    return Scaffold(
      appBar: AppBar(title: const Text('Message templates')),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'fab-templates',
        onPressed: () => _add(context),
        icon: const Icon(Icons.add),
        label: const Text('New template'),
      ),
      body: ListView(padding: const EdgeInsets.only(bottom: 96), children: [
        const Padding(padding: EdgeInsets.all(16), child: Text('Placeholders: $placeholderHelp')),
        if (store.customTemplates.isNotEmpty) ...[
          const ListTile(title: Text('My templates', style: TextStyle(fontWeight: FontWeight.bold))),
          for (final t in store.customTemplates)
            ListTile(
              title: Text(t.text),
              subtitle: Text('${t.type} · ${languages[t.lang] ?? t.lang} · ${tones[t.tone] ?? t.tone}'),
              trailing: IconButton(
                tooltip: 'Delete',
                icon: const Icon(Icons.delete_outline),
                onPressed: () => store.removeCustomTemplate(t.id),
              ),
            ),
        ],
        const ListTile(title: Text('Built-in', style: TextStyle(fontWeight: FontWeight.bold))),
        for (final t in builtinTemplates)
          ListTile(
            dense: true,
            title: Text(t.text),
            subtitle: Text('${t.type} · ${languages[t.lang] ?? t.lang} · ${tones[t.tone] ?? t.tone}'),
          ),
      ]),
    );
  }
}
