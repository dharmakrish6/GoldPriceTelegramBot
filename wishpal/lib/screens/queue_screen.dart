import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/messages.dart';
import '../core/models.dart';
import '../data/store.dart';
import '../widgets/common.dart';
import 'send_wish_sheet.dart';

class QueueItem {
  final Person? person;
  final Occasion? occasion;
  final String label;
  String message;
  bool done = false;
  bool skipped = false;
  QueueItem({this.person, this.occasion, required this.label, required this.message});
}

/// Sends personalised wishes one after another: tap send, WhatsApp opens,
/// come back and the next one is ready.
class QueueScreen extends StatefulWidget {
  final String title;
  final List<QueueItem> items;
  const QueueScreen({super.key, required this.title, required this.items});

  @override
  State<QueueScreen> createState() => _QueueScreenState();
}

class _QueueScreenState extends State<QueueScreen> {
  int index = 0;
  final ctrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    if (widget.items.isNotEmpty) ctrl.text = widget.items.first.message;
  }

  @override
  void dispose() {
    ctrl.dispose();
    super.dispose();
  }

  void _advance() {
    setState(() {
      index++;
      if (index < widget.items.length) ctrl.text = widget.items[index].message;
    });
  }

  Future<void> _send(AppStore store) async {
    final item = widget.items[index];
    item.message = ctrl.text;
    final number = normalizePhone(item.person?.phone, store.settings.countryCode);
    if (!await openWhatsApp(context, number, item.message)) return;
    item.done = true;
    await store.logWish(occasion: item.occasion, person: item.person, label: item.label, message: item.message);
    _advance();
  }

  @override
  Widget build(BuildContext context) {
    final store = context.read<AppStore>();
    final items = widget.items;
    final finished = index >= items.length;
    final sent = items.where((i) => i.done).length;

    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: finished
          ? EmptyState(
              emoji: '🎉',
              title: 'All done!',
              message: 'Sent $sent of ${items.length} wishes.'
                  '${items.any((i) => i.skipped) ? ' Skipped ${items.where((i) => i.skipped).length}.' : ''}',
              action: FilledButton(onPressed: () => Navigator.pop(context), child: const Text('Close')),
            )
          : ListView(padding: const EdgeInsets.all(16), children: [
              LinearProgressIndicator(value: index / items.length),
              const SizedBox(height: 8),
              Text('${index + 1} of ${items.length}', textAlign: TextAlign.center),
              const SizedBox(height: 16),
              Row(children: [
                Avatar(items[index].person?.name ?? '?', radius: 28),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(items[index].person?.name ?? 'Pick a chat', style: Theme.of(context).textTheme.titleLarge),
                    Text(
                      (items[index].person?.phone.isNotEmpty ?? false)
                          ? items[index].person!.phone
                          : 'No number saved: WhatsApp will ask you to pick a chat',
                    ),
                  ]),
                ),
              ]),
              const SizedBox(height: 16),
              TextField(
                controller: ctrl,
                minLines: 4,
                maxLines: 10,
                decoration: const InputDecoration(border: OutlineInputBorder(), labelText: 'Message'),
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: whatsappGreen,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
                onPressed: () => _send(store),
                icon: const Icon(Icons.chat),
                label: const Text('Send on WhatsApp & next'),
              ),
              TextButton(
                onPressed: () {
                  items[index].skipped = true;
                  _advance();
                },
                child: const Text('Skip'),
              ),
            ]),
    );
  }
}
