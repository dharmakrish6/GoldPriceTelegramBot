import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/models.dart';
import '../data/store.dart';
import '../widgets/common.dart';

/// Add or edit any occasion: optionally linked to a person, yearly or one-time.
class OccasionScreen extends StatefulWidget {
  final Occasion? occasion;
  final String? personId;
  final DateTime? initialDate;
  const OccasionScreen({super.key, this.occasion, this.personId, this.initialDate});
  @override
  State<OccasionScreen> createState() => _OccasionScreenState();
}

class _OccasionScreenState extends State<OccasionScreen> {
  late final AppStore store;
  late final TextEditingController title;
  late OccasionType type;
  String? personId;
  late DayMonthYear date;
  late bool recurring;

  @override
  void initState() {
    super.initState();
    store = context.read<AppStore>();
    final o = widget.occasion;
    final init = widget.initialDate ?? DateTime.now();
    title = TextEditingController(text: o?.title ?? '');
    type = o?.type ?? OccasionType.other;
    personId = o?.personId ?? widget.personId;
    date = o != null ? (year: o.year, month: o.month, day: o.day) : (year: null, month: init.month, day: init.day);
    recurring = o?.recurring ?? true;
  }

  @override
  void dispose() {
    title.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (type == OccasionType.other && title.text.trim().isEmpty) {
      toast(context, 'Give it a title, e.g. “Graduation day”.');
      return;
    }
    if (type != OccasionType.other && personId == null) {
      toast(context, 'Pick the person for this ${type.label.toLowerCase()}.');
      return;
    }
    if (!recurring && date.year == null) {
      toast(context, 'One-time reminders need a year.');
      return;
    }
    final o = widget.occasion ?? Occasion(type: type, month: date.month, day: date.day);
    o
      ..type = type
      ..title = title.text.trim()
      ..personId = personId
      ..month = date.month
      ..day = date.day
      ..year = date.year
      ..recurring = recurring;
    await store.upsertOccasion(o);
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final people = [...store.persons]..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.occasion == null ? 'New occasion' : 'Edit occasion'),
        actions: [
          if (widget.occasion != null)
            IconButton(
              tooltip: 'Delete',
              icon: const Icon(Icons.delete_outline),
              onPressed: () async {
                await store.deleteOccasion(widget.occasion!.id);
                if (context.mounted) Navigator.pop(context);
              },
            ),
        ],
      ),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        SegmentedButton<OccasionType>(
          segments: [
            for (final t in OccasionType.values) ButtonSegment(value: t, label: Text('${t.emoji} ${t.label}')),
          ],
          selected: {type},
          onSelectionChanged: (s) => setState(() => type = s.first),
        ),
        const SizedBox(height: 16),
        TextField(
          controller: title,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(
            labelText: type == OccasionType.other ? 'Title' : 'Note (optional)',
            hintText: 'Graduation, house warming, Mom’s surgery check-up…',
            border: const OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 16),
        DropdownButtonFormField<String?>(
          initialValue: people.any((p) => p.id == personId) ? personId : null,
          decoration: const InputDecoration(labelText: 'Person (optional)', border: OutlineInputBorder()),
          items: [
            const DropdownMenuItem(value: null, child: Text('— Nobody / general reminder —')),
            for (final p in people) DropdownMenuItem(value: p.id, child: Text(p.name)),
          ],
          onChanged: (v) => setState(() => personId = v),
        ),
        const SizedBox(height: 8),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.event),
          title: const Text('Date'),
          subtitle: Text(formatDmy(date)),
          trailing: const Icon(Icons.edit),
          onTap: () async {
            final v = await pickDayMonthYear(context, initial: date, allowNoYear: recurring);
            if (v != null) setState(() => date = v);
          },
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Repeats every year'),
          subtitle: Text(recurring ? 'You’ll be reminded every year' : 'One-time reminder'),
          value: recurring,
          onChanged: (v) => setState(() => recurring = v),
        ),
        const SizedBox(height: 24),
        FilledButton.icon(onPressed: _save, icon: const Icon(Icons.save), label: const Text('Save')),
      ]),
    );
  }
}
