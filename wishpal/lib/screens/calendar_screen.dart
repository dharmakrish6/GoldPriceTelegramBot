import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/dates.dart';
import '../core/models.dart';
import '../data/store.dart';
import '../widgets/common.dart';
import 'occasion_screen.dart';

class CalendarScreen extends StatefulWidget {
  const CalendarScreen({super.key});
  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> {
  DateTime month = DateTime(DateTime.now().year, DateTime.now().month);
  DateTime selected = dateOnly(DateTime.now());

  Color _typeColor(OccasionType t, ColorScheme cs) => switch (t) {
        OccasionType.birthday => Colors.orange,
        OccasionType.anniversary => Colors.pink,
        OccasionType.other => cs.primary,
      };

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final cs = Theme.of(context).colorScheme;
    final today = dateOnly(DateTime.now());
    final firstWeekday = DateTime(month.year, month.month, 1).weekday % 7; // Sunday = 0
    final days = daysInMonth(month.month, month.year);
    final cells = firstWeekday + days;
    final dayList = occurrencesOn(store.occasions, selected);

    return Scaffold(
      appBar: AppBar(
        title: Text('${monthNames[month.month - 1]} ${month.year}'),
        actions: [
          IconButton(
            tooltip: 'Previous month',
            icon: const Icon(Icons.chevron_left),
            onPressed: () => setState(() => month = DateTime(month.year, month.month - 1)),
          ),
          TextButton(
            onPressed: () => setState(() {
              month = DateTime(today.year, today.month);
              selected = today;
            }),
            child: const Text('Today'),
          ),
          IconButton(
            tooltip: 'Next month',
            icon: const Icon(Icons.chevron_right),
            onPressed: () => setState(() => month = DateTime(month.year, month.month + 1)),
          ),
        ],
      ),
      body: GestureDetector(
        onHorizontalDragEnd: (d) {
          final v = d.primaryVelocity ?? 0;
          if (v.abs() < 200) return;
          setState(() => month = DateTime(month.year, month.month + (v < 0 ? 1 : -1)));
        },
        child: ListView(children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Row(children: [
              for (final d in ['S', 'M', 'T', 'W', 'T', 'F', 'S'])
                Expanded(child: Center(child: Text(d, style: TextStyle(color: cs.outline)))),
            ]),
          ),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            padding: const EdgeInsets.all(8),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 7, childAspectRatio: 0.9),
            itemCount: (cells / 7).ceil() * 7,
            itemBuilder: (_, i) {
              final dayNum = i - firstWeekday + 1;
              if (dayNum < 1 || dayNum > days) return const SizedBox.shrink();
              final date = DateTime(month.year, month.month, dayNum);
              final occ = occurrencesOn(store.occasions, date);
              final isToday = date == today;
              final isSel = date == selected;
              return InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => setState(() => selected = date),
                child: Container(
                  margin: const EdgeInsets.all(2),
                  decoration: BoxDecoration(
                    color: isSel ? cs.primaryContainer : null,
                    border: isToday ? Border.all(color: cs.primary, width: 2) : null,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Text('$dayNum', style: TextStyle(fontWeight: isToday ? FontWeight.bold : null)),
                    const SizedBox(height: 4),
                    Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                      for (final o in occ.take(3))
                        Container(
                          width: 6,
                          height: 6,
                          margin: const EdgeInsets.symmetric(horizontal: 1),
                          decoration: BoxDecoration(color: _typeColor(o.occasion.type, cs), shape: BoxShape.circle),
                        ),
                    ]),
                  ]),
                ),
              );
            },
          ),
          SectionHeader(
            '${selected.day} ${monthNames[selected.month - 1]} ${selected.year}',
            trailing: IconButton(
              tooltip: 'Add occasion on this day',
              icon: const Icon(Icons.add),
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => OccasionScreen(initialDate: selected)),
              ),
            ),
          ),
          if (dayList.isEmpty)
            const Padding(padding: EdgeInsets.all(16), child: Text('Nothing on this day.'))
          else
            for (final o in dayList) OccurrenceTile(o, showCountdown: o.inDays > 0),
          const SizedBox(height: 80),
        ]),
      ),
    );
  }
}
