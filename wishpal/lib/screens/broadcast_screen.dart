import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/messages.dart';
import '../core/models.dart';
import '../data/store.dart';
import '../widgets/common.dart';
import 'queue_screen.dart';

/// Festival / group greetings: one personalised message per person, sent in a queue.
class BroadcastScreen extends StatefulWidget {
  const BroadcastScreen({super.key});
  @override
  State<BroadcastScreen> createState() => _BroadcastScreenState();
}

class _BroadcastScreenState extends State<BroadcastScreen> {
  Festival festival = festivals.first;
  final text = TextEditingController(text: festivals.first.text);
  final selected = <String>{};
  String? relation;

  @override
  void dispose() {
    text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final people = store.persons.where((p) => relation == null || p.relation == relation).toList()
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    final allSelected = people.isNotEmpty && people.every((p) => selected.contains(p.id));

    return Scaffold(
      appBar: AppBar(title: const Text('Festival greetings')),
      body: ListView(children: [
        SizedBox(
          height: 56,
          child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 12), children: [
            for (final f in festivals)
              Padding(
                padding: const EdgeInsets.only(right: 6, top: 8),
                child: ChoiceChip(
                  label: Text('${f.emoji} ${f.name}'),
                  selected: f == festival,
                  onSelected: (_) => setState(() {
                    festival = f;
                    text.text = f.text;
                  }),
                ),
              ),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.all(12),
          child: TextField(
            controller: text,
            minLines: 3,
            maxLines: 8,
            decoration: const InputDecoration(
              labelText: 'Message',
              helperText: '{first} becomes each person’s first name',
              border: OutlineInputBorder(),
            ),
          ),
        ),
        SectionHeader(
          'Send to (${selected.length})',
          trailing: TextButton(
            onPressed: () => setState(() {
              if (allSelected) {
                selected.removeAll(people.map((p) => p.id));
              } else {
                selected.addAll(people.map((p) => p.id));
              }
            }),
            child: Text(allSelected ? 'Clear' : 'Select all'),
          ),
        ),
        SizedBox(
          height: 44,
          child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 12), children: [
            for (final r in [null, ...relations])
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: FilterChip(
                  label: Text(r ?? 'Everyone'),
                  selected: relation == r,
                  onSelected: (_) => setState(() => relation = r),
                ),
              ),
          ]),
        ),
        if (people.isEmpty) const Padding(padding: EdgeInsets.all(16), child: Text('No people in this group yet.')),
        for (final p in people)
          CheckboxListTile(
            value: selected.contains(p.id),
            onChanged: (v) => setState(() => v! ? selected.add(p.id) : selected.remove(p.id)),
            secondary: Avatar(p.name, radius: 18),
            title: Text(p.name),
            subtitle: Text(p.phone.isEmpty ? 'No number (you’ll pick the chat)' : p.phone),
          ),
        const SizedBox(height: 90),
      ]),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: whatsappGreen, foregroundColor: Colors.white),
            onPressed: selected.isEmpty
                ? null
                : () {
                    final chosen = store.persons.where((p) => selected.contains(p.id)).toList();
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => QueueScreen(
                          title: '${festival.emoji} ${festival.name}',
                          items: [
                            for (final p in chosen)
                              QueueItem(
                                person: p,
                                label: festival.name,
                                message: store.withSignature(fillTemplate(text.text, {
                                  'first': firstName(p.name),
                                  'name': p.name,
                                  'sender': store.settings.senderName,
                                })),
                              ),
                          ],
                        ),
                      ),
                    );
                  },
            icon: const Icon(Icons.send),
            label: Text('Start sending to ${selected.length}'),
          ),
        ),
      ),
    );
  }
}
