import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/dates.dart';
import '../core/models.dart';
import '../data/store.dart';
import '../widgets/common.dart';
import 'import_screen.dart';
import 'occasion_screen.dart';
import 'person_screen.dart';

class ContactsScreen extends StatefulWidget {
  const ContactsScreen({super.key});
  @override
  State<ContactsScreen> createState() => _ContactsScreenState();
}

enum _Sort { name, next }

class _ContactsScreenState extends State<ContactsScreen> {
  String query = '';
  String? relation;
  _Sort sort = _Sort.next;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final now = DateTime.now();

    (int, Occasion)? nextFor(Person p) {
      (int, Occasion)? best;
      for (final o in store.occasionsFor(p.id)) {
        final d = nextOccurrence(o, now);
        if (d == null) continue;
        final n = daysBetween(now, d);
        if (best == null || n < best.$1) best = (n, o);
      }
      return best;
    }

    final q = query.toLowerCase();
    final people = store.persons
        .where((p) => q.isEmpty || p.name.toLowerCase().contains(q) || p.phone.contains(q))
        .where((p) => relation == null || p.relation == relation)
        .map((p) => (p, nextFor(p)))
        .toList();
    people.sort((a, b) {
      if (a.$1.favourite != b.$1.favourite) return a.$1.favourite ? -1 : 1;
      if (sort == _Sort.next) {
        final x = a.$2?.$1 ?? 9999, y = b.$2?.$1 ?? 9999;
        if (x != y) return x - y;
      }
      return a.$1.name.toLowerCase().compareTo(b.$1.name.toLowerCase());
    });

    final standalone = store.occasions.where((o) => o.personId == null).toList()
      ..sort((a, b) => (a.month * 32 + a.day) - (b.month * 32 + b.day));

    return Scaffold(
      appBar: AppBar(
        title: Text('People (${store.persons.length})'),
        actions: [
          PopupMenuButton<_Sort>(
            icon: const Icon(Icons.sort),
            initialValue: sort,
            onSelected: (s) => setState(() => sort = s),
            itemBuilder: (_) => const [
              PopupMenuItem(value: _Sort.next, child: Text('Next occasion first')),
              PopupMenuItem(value: _Sort.name, child: Text('Name A–Z')),
            ],
          ),
          IconButton(
            tooltip: 'Import',
            icon: const Icon(Icons.download),
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ImportScreen())),
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(108),
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
              child: SearchBar(
                hintText: 'Search name or number',
                leading: const Icon(Icons.search),
                elevation: const WidgetStatePropertyAll(0),
                onChanged: (v) => setState(() => query = v),
              ),
            ),
            SizedBox(
              height: 44,
              child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 12), children: [
                for (final r in [null, ...relations])
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: FilterChip(
                      label: Text(r ?? 'All'),
                      selected: relation == r,
                      onSelected: (_) => setState(() => relation = r),
                    ),
                  ),
              ]),
            ),
          ]),
        ),
      ),
      body: store.persons.isEmpty && standalone.isEmpty
          ? EmptyState(
              emoji: '👥',
              title: 'No people yet',
              message: 'Import from your phone contacts or calendar, or add someone manually.',
              action: FilledButton.icon(
                onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ImportScreen())),
                icon: const Icon(Icons.download),
                label: const Text('Import'),
              ),
            )
          : ListView(children: [
              for (final (p, next) in people)
                ListTile(
                  leading: Avatar(p.name),
                  title: Row(children: [
                    Flexible(child: Text(p.name, overflow: TextOverflow.ellipsis)),
                    if (p.favourite) const Padding(padding: EdgeInsets.only(left: 4), child: Icon(Icons.star, size: 16, color: Colors.amber)),
                  ]),
                  subtitle: Text([
                    if (next != null)
                      '${next.$2.type.emoji} ${formatDayMonth(next.$2.month, next.$2.day)} · ${countdownLabel(next.$1).toLowerCase()}',
                    if (next == null) 'No dates yet',
                    if (p.phone.isEmpty) 'no number',
                  ].join(' · ')),
                  trailing: Text(p.relation, style: Theme.of(context).textTheme.bodySmall),
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => PersonScreen(person: p))),
                ),
              if (standalone.isNotEmpty) ...[
                const SectionHeader('Other reminders'),
                for (final o in standalone)
                  ListTile(
                    leading: CircleAvatar(child: Text(o.type.emoji)),
                    title: Text(store.labelFor(o)),
                    subtitle: Text('${formatDayMonth(o.month, o.day)}${o.recurring ? ' · every year' : ' ${o.year}'}'),
                    onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => OccasionScreen(occasion: o))),
                  ),
              ],
              const SizedBox(height: 96),
            ]),
      floatingActionButton: FloatingActionButton(
        heroTag: 'fab-people',
        tooltip: 'Add person',
        onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const PersonScreen())),
        child: const Icon(Icons.person_add),
      ),
    );
  }
}
