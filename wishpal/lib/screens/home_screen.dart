import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../core/dates.dart';
import '../data/store.dart';
import '../widgets/common.dart';
import 'import_screen.dart';
import 'person_screen.dart';
import 'queue_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  String _greeting() {
    final h = DateTime.now().hour;
    if (h < 12) return 'Good morning';
    if (h < 17) return 'Good afternoon';
    return 'Good evening';
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final now = DateTime.now();
    final all = upcoming(store.occasions, now, store.settings.upcomingDays);
    final today = all.where((o) => o.inDays == 0).toList();
    final soon = all.where((o) => o.inDays > 0).toList();
    final pending = today.where((o) => !store.wishedFor(o.occasion, o.date)).toList();
    final thisMonth = store.occasions.where((o) => o.month == now.month).length;
    final wishedThisYear = store.wishes.where((w) => w.at.year == now.year).length;
    final theme = Theme.of(context);
    final name = store.settings.senderName.trim();

    return Scaffold(
      body: CustomScrollView(slivers: [
        SliverAppBar.large(
          title: Text(name.isEmpty ? _greeting() : '${_greeting()}, ${name.split(' ').first}'),
          actions: [
            IconButton(
              tooltip: 'Import',
              icon: const Icon(Icons.download),
              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ImportScreen())),
            ),
          ],
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text(DateFormat('EEEE, d MMMM').format(now), style: theme.textTheme.titleMedium),
          ),
        ),
        if (store.occasions.isEmpty)
          SliverFillRemaining(
            hasScrollBody: false,
            child: EmptyState(
              emoji: '🎈',
              title: 'Never miss a birthday again',
              message: 'Import birthdays from your phone calendar or contacts, or add someone yourself.',
              action: Wrap(spacing: 8, children: [
                FilledButton.icon(
                  onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ImportScreen())),
                  icon: const Icon(Icons.download),
                  label: const Text('Import'),
                ),
                OutlinedButton.icon(
                  onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const PersonScreen())),
                  icon: const Icon(Icons.person_add),
                  label: const Text('Add person'),
                ),
              ]),
            ),
          )
        else ...[
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
              child: Row(children: [
                _Stat('${store.persons.length}', 'people'),
                _Stat('$thisMonth', 'this month'),
                _Stat('$wishedThisYear', 'wishes sent ${now.year}'),
              ]),
            ),
          ),
          SliverToBoxAdapter(
            child: SectionHeader(
              today.isEmpty ? 'Today' : '🎉 Today (${today.length})',
              trailing: pending.length > 1
                  ? TextButton.icon(
                      icon: const Icon(Icons.playlist_play),
                      label: const Text('Wish everyone'),
                      onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => QueueScreen(
                            title: 'Today’s wishes',
                            items: [
                              for (final o in pending)
                                QueueItem(
                                  person: store.personById(o.occasion.personId),
                                  occasion: o.occasion,
                                  label: store.labelFor(o.occasion),
                                  message: store.suggestMessage(o.occasion, store.personById(o.occasion.personId), on: o.date),
                                ),
                            ],
                          ),
                        ),
                      ),
                    )
                  : null,
            ),
          ),
          if (today.isEmpty)
            const SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: Text('No birthdays or occasions today. 🌤️'),
              ),
            )
          else
            SliverList.list(children: [
              for (final o in today)
                Card(
                  margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                  color: theme.colorScheme.primaryContainer,
                  child: OccurrenceTile(o, showCountdown: false),
                ),
            ]),
          SliverToBoxAdapter(child: SectionHeader('Coming up · next ${store.settings.upcomingDays} days')),
          if (soon.isEmpty)
            const SliverToBoxAdapter(
              child: Padding(padding: EdgeInsets.all(16), child: Text('Nothing coming up. Enjoy the calm! 😌')),
            )
          else
            SliverList.builder(itemCount: soon.length, itemBuilder: (_, i) => OccurrenceTile(soon[i])),
          const SliverToBoxAdapter(child: SizedBox(height: 96)),
        ],
      ]),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'fab-home',
        onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const PersonScreen())),
        icon: const Icon(Icons.person_add),
        label: const Text('Add'),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  final String value;
  final String label;
  const _Stat(this.value, this.label);
  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Expanded(
      child: Card(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
          child: Column(children: [
            Text(value, style: t.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold)),
            Text(label, style: t.textTheme.bodySmall, textAlign: TextAlign.center),
          ]),
        ),
      ),
    );
  }
}
