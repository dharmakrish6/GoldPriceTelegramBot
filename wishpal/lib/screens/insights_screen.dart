import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../core/dates.dart';
import '../core/models.dart';
import '../data/store.dart';
import '../widgets/common.dart';

class InsightsScreen extends StatelessWidget {
  const InsightsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final now = DateTime.now();
    final theme = Theme.of(context);

    // Occasions so far this year and how many were wished.
    var due = 0, wished = 0;
    for (final o in store.occasions.where((o) => o.personId != null)) {
      final d = occurrenceInYear(o, now.year);
      if (d == null || d.isAfter(now)) continue;
      due++;
      if (store.wishedFor(o, d)) wished++;
    }
    final rate = due == 0 ? null : (wished * 100 / due).round();

    final perMonth = List.filled(12, 0);
    for (final o in store.occasions.where((o) => o.type == OccasionType.birthday)) {
      perMonth[o.month - 1]++;
    }
    final maxMonth = perMonth.fold<int>(0, (a, b) => a > b ? a : b);
    final busiest = maxMonth == 0 ? null : monthNames[perMonth.indexOf(maxMonth)];

    final milestones = upcoming(store.occasions, now, 365).where((o) => milestone(o.occasion.type, o.years) != null).toList();
    final recent = [...store.wishes]..sort((a, b) => b.at.compareTo(a.at));
    final noNumber = store.persons.where((p) => p.phone.isEmpty).length;
    final noBirthday = store.persons.where((p) => store.occasionOfType(p.id, OccasionType.birthday) == null).length;

    return Scaffold(
      appBar: AppBar(title: const Text('Insights')),
      body: ListView(padding: const EdgeInsets.only(bottom: 32), children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: Card(
            color: theme.colorScheme.primaryContainer,
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Row(children: [
                Text(rate == null ? '🌱' : (rate >= 80 ? '🏆' : rate >= 50 ? '👍' : '💪'), style: const TextStyle(fontSize: 44)),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(rate == null ? 'No occasions yet this year' : '$rate% wished in ${now.year}',
                        style: theme.textTheme.titleLarge),
                    Text('$wished of $due birthdays & anniversaries so far'),
                  ]),
                ),
              ]),
            ),
          ),
        ),
        const SectionHeader('Birthdays by month'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: SizedBox(
            height: 140,
            child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              for (var m = 0; m < 12; m++)
                Expanded(
                  child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                    if (perMonth[m] > 0) Text('${perMonth[m]}', style: theme.textTheme.labelSmall),
                    Container(
                      height: maxMonth == 0 ? 2 : 2 + 96 * perMonth[m] / maxMonth,
                      margin: const EdgeInsets.symmetric(horizontal: 3),
                      decoration: BoxDecoration(
                        color: m == now.month - 1 ? theme.colorScheme.primary : theme.colorScheme.primary.withValues(alpha: 0.45),
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(monthShort[m][0], style: theme.textTheme.labelSmall),
                  ]),
                ),
            ]),
          ),
        ),
        if (busiest != null)
          Padding(padding: const EdgeInsets.fromLTRB(16, 8, 16, 0), child: Text('Busiest month: $busiest 🎉 Plan your budget!')),
        if (noNumber > 0 || noBirthday > 0) ...[
          const SectionHeader('To-do'),
          if (noNumber > 0)
            ListTile(leading: const Icon(Icons.phone_disabled), title: Text(noNumber == 1 ? '1 person has no WhatsApp number' : '$noNumber people have no WhatsApp number')),
          if (noBirthday > 0)
            ListTile(leading: const Icon(Icons.cake_outlined), title: Text(noBirthday == 1 ? '1 person has no birthday saved' : '$noBirthday people have no birthday saved')),
        ],
        const SectionHeader('Milestones in the next 12 months'),
        if (milestones.isEmpty)
          const Padding(padding: EdgeInsets.all(16), child: Text('Add birth years to see milestone birthdays.')),
        for (final o in milestones) OccurrenceTile(o),
        const SectionHeader('Recent wishes'),
        if (recent.isEmpty) const Padding(padding: EdgeInsets.all(16), child: Text('No wishes sent yet.')),
        for (final w in recent.take(15))
          ListTile(
            dense: true,
            leading: const Icon(Icons.check_circle, color: whatsappGreen),
            title: Text(w.label),
            subtitle: Text(w.message, maxLines: 1, overflow: TextOverflow.ellipsis),
            trailing: Text(DateFormat('d MMM').format(w.at)),
          ),
      ]),
    );
  }
}
