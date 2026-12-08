import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/dates.dart';
import '../core/models.dart';
import '../data/store.dart';
import '../screens/send_wish_sheet.dart';

const whatsappGreen = Color(0xFF25D366);

Color colorFor(String seed) {
  const palette = [
    Color(0xFFEF6C00), Color(0xFF8E24AA), Color(0xFF1E88E5), Color(0xFF00897B),
    Color(0xFFD81B60), Color(0xFF6D4C41), Color(0xFF3949AB), Color(0xFF7CB342),
  ];
  return palette[seed.codeUnits.fold<int>(0, (a, b) => a + b) % palette.length];
}

String initials(String name) {
  final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
  if (parts.isEmpty) return '?';
  if (parts.length == 1) return parts.first.characters.first.toUpperCase();
  return (parts.first.characters.first + parts.last.characters.first).toUpperCase();
}

class Avatar extends StatelessWidget {
  final String name;
  final double radius;
  final String? badge;
  const Avatar(this.name, {super.key, this.radius = 22, this.badge});

  @override
  Widget build(BuildContext context) {
    final avatar = CircleAvatar(
      radius: radius,
      backgroundColor: colorFor(name),
      child: Text(initials(name),
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: radius * 0.75)),
    );
    if (badge == null) return avatar;
    return Stack(clipBehavior: Clip.none, children: [
      avatar,
      Positioned(right: -4, bottom: -4, child: Text(badge!, style: TextStyle(fontSize: radius * 0.75))),
    ]);
  }
}

/// A row for one upcoming occurrence with a WhatsApp button.
class OccurrenceTile extends StatelessWidget {
  final Occurrence occ;
  final bool showCountdown;
  const OccurrenceTile(this.occ, {super.key, this.showCountdown = true});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final o = occ.occasion;
    final person = store.personById(o.personId);
    final wished = store.wishedFor(o, occ.date);
    final ms = milestone(o.type, occ.years);
    final theme = Theme.of(context);

    final details = <String>[
      formatDayMonth(occ.date.month, occ.date.day),
      if (occ.years != null && o.type == OccasionType.birthday) 'turns ${occ.years}',
      if (occ.years != null && o.type == OccasionType.anniversary) '${ordinal(occ.years!)} year',
      if (person?.relation.isNotEmpty == true) person!.relation,
    ];

    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
      leading: Avatar(person?.name ?? store.labelFor(o), badge: o.type.emoji),
      title: Text(store.labelFor(o), maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(details.join(' · ')),
        if (ms != null)
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text('⭐ $ms', style: TextStyle(color: theme.colorScheme.tertiary, fontWeight: FontWeight.w600)),
          ),
      ]),
      onTap: () => showSendWishSheet(context, occasion: o, on: occ.date),
      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
        if (showCountdown && occ.inDays > 0) CountdownChip(occ.inDays),
        if (wished)
          const Padding(
            padding: EdgeInsets.only(left: 6),
            child: Chip(label: Text('Wished ✓'), visualDensity: VisualDensity.compact),
          )
        else
          IconButton.filled(
            tooltip: 'Wish on WhatsApp',
            style: IconButton.styleFrom(backgroundColor: whatsappGreen, foregroundColor: Colors.white),
            onPressed: () => showSendWishSheet(context, occasion: o, on: occ.date),
            icon: const Icon(Icons.chat),
          ),
      ]),
    );
  }
}

class CountdownChip extends StatelessWidget {
  final int days;
  const CountdownChip(this.days, {super.key});
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final urgent = days <= 2;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: urgent ? cs.errorContainer : cs.secondaryContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(days == 1 ? 'Tomorrow' : '${days}d',
          style: TextStyle(fontSize: 12, color: urgent ? cs.onErrorContainer : cs.onSecondaryContainer)),
    );
  }
}

class SectionHeader extends StatelessWidget {
  final String text;
  final Widget? trailing;
  const SectionHeader(this.text, {super.key, this.trailing});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 20, 8, 4),
        child: Row(children: [
          Expanded(
            child: Text(text,
                style: Theme.of(context).textTheme.titleSmall?.copyWith(color: Theme.of(context).colorScheme.primary)),
          ),
          ?trailing,
        ]),
      );
}

class EmptyState extends StatelessWidget {
  final String emoji;
  final String title;
  final String message;
  final Widget? action;
  const EmptyState({super.key, required this.emoji, required this.title, required this.message, this.action});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.all(32),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(emoji, style: const TextStyle(fontSize: 56)),
          const SizedBox(height: 12),
          Text(title, style: Theme.of(context).textTheme.titleLarge, textAlign: TextAlign.center),
          const SizedBox(height: 8),
          Text(message, textAlign: TextAlign.center),
          if (action != null) ...[const SizedBox(height: 16), action!],
        ]),
      );
}

typedef DayMonthYear = ({int? year, int month, int day});

/// Date picker that allows "year unknown" (common for birthdays).
Future<DayMonthYear?> pickDayMonthYear(BuildContext context, {DayMonthYear? initial, String title = 'Pick date', bool allowNoYear = true}) {
  var month = initial?.month ?? DateTime.now().month;
  var day = initial?.day ?? DateTime.now().day;
  final yearCtrl = TextEditingController(text: initial?.year?.toString() ?? '');
  return showDialog<DayMonthYear>(
    context: context,
    builder: (ctx) => StatefulBuilder(builder: (ctx, setState) {
      final maxDay = daysInMonth(month);
      if (day > maxDay) day = maxDay;
      return AlertDialog(
        title: Text(title),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          Row(children: [
            Expanded(
              flex: 3,
              child: DropdownButtonFormField<int>(
                initialValue: month,
                decoration: const InputDecoration(labelText: 'Month'),
                items: [for (var m = 1; m <= 12; m++) DropdownMenuItem(value: m, child: Text(monthNames[m - 1]))],
                onChanged: (v) => setState(() => month = v!),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              flex: 2,
              child: DropdownButtonFormField<int>(
                key: ValueKey(maxDay),
                initialValue: day,
                decoration: const InputDecoration(labelText: 'Day'),
                items: [for (var d = 1; d <= maxDay; d++) DropdownMenuItem(value: d, child: Text('$d'))],
                onChanged: (v) => setState(() => day = v!),
              ),
            ),
          ]),
          const SizedBox(height: 12),
          TextField(
            controller: yearCtrl,
            keyboardType: TextInputType.number,
            maxLength: 4,
            decoration: InputDecoration(
              labelText: allowNoYear ? 'Year (optional, for age)' : 'Year',
              helperText: allowNoYear ? 'Leave empty if you don’t know' : null,
              counterText: '',
            ),
          ),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(
            onPressed: () {
              final y = int.tryParse(yearCtrl.text.trim());
              final validYear = y != null && y >= 1900 && y <= DateTime.now().year + 50 ? y : null;
              if (!allowNoYear && validYear == null) return;
              if (month == 2 && day == 29 && validYear != null && !isLeap(validYear)) day = 28;
              Navigator.pop(ctx, (year: validYear, month: month, day: day));
            },
            child: const Text('OK'),
          ),
        ],
      );
    }),
  );
}

String formatDmy(DayMonthYear? d) {
  if (d == null) return 'Not set';
  final base = '${d.day} ${monthNames[d.month - 1]}';
  return d.year != null ? '$base ${d.year}' : base;
}

void toast(BuildContext context, String msg) =>
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg), behavior: SnackBarBehavior.floating));
