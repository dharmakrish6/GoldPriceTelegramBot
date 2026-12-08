import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../core/dates.dart';
import '../core/models.dart';
import '../data/store.dart';
import '../widgets/common.dart';
import 'occasion_screen.dart';
import 'send_wish_sheet.dart';

/// Add or edit a person, their birthday / anniversary, notes and other occasions.
class PersonScreen extends StatefulWidget {
  final Person? person;
  const PersonScreen({super.key, this.person});
  @override
  State<PersonScreen> createState() => _PersonScreenState();
}

class _PersonScreenState extends State<PersonScreen> {
  final form = GlobalKey<FormState>();
  late final AppStore store;
  late Person person;
  late bool isNew;
  late final TextEditingController name, phone, notes;
  String relation = 'Friend';
  bool favourite = false;
  DayMonthYear? birthday, anniversary;

  @override
  void initState() {
    super.initState();
    store = context.read<AppStore>();
    isNew = widget.person == null;
    person = widget.person ?? Person(name: '');
    name = TextEditingController(text: person.name);
    phone = TextEditingController(text: person.phone);
    notes = TextEditingController(text: person.notes);
    relation = relations.contains(person.relation) ? person.relation : 'Other';
    favourite = person.favourite;
    DayMonthYear? of(OccasionType t) {
      final o = store.occasionOfType(person.id, t);
      return o == null ? null : (year: o.year, month: o.month, day: o.day);
    }

    birthday = of(OccasionType.birthday);
    anniversary = of(OccasionType.anniversary);
  }

  @override
  void dispose() {
    name.dispose();
    phone.dispose();
    notes.dispose();
    super.dispose();
  }

  Future<bool> _save({bool pop = true}) async {
    if (!form.currentState!.validate()) return false;
    person
      ..name = name.text.trim()
      ..phone = phone.text.trim()
      ..notes = notes.text.trim()
      ..relation = relation
      ..favourite = favourite;
    store.setPersonDate(person, OccasionType.birthday, birthday);
    store.setPersonDate(person, OccasionType.anniversary, anniversary);
    await store.upsertPerson(person);
    isNew = false;
    if (pop && mounted) Navigator.pop(context);
    return true;
  }

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Delete ${person.name}?'),
        content: const Text('Their birthday, anniversary and other reminders will be removed too.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Delete')),
        ],
      ),
    );
    if (ok == true) {
      await store.deletePerson(person.id);
      if (mounted) Navigator.pop(context);
    }
  }

  Widget _dateTile(String label, String emoji, DayMonthYear? value, ValueChanged<DayMonthYear?> onChanged) {
    String sub = formatDmy(value);
    if (value != null) {
      final o = Occasion(type: OccasionType.birthday, month: value.month, day: value.day, year: value.year);
      final next = nextOccurrence(o, DateTime.now());
      if (next != null) {
        final n = daysBetween(DateTime.now(), next);
        final y = yearsOn(o, next);
        sub += ' · ${countdownLabel(n).toLowerCase()}';
        if (y != null) sub += label == 'Birthday' ? ' (turns $y)' : ' (${ordinal(y)})';
        if (label == 'Birthday') sub += ' · ${zodiac(value.month, value.day)}';
      }
    }
    return ListTile(
      leading: CircleAvatar(child: Text(emoji)),
      title: Text(label),
      subtitle: Text(sub),
      onTap: () async {
        final v = await pickDayMonthYear(context, initial: value, title: label);
        if (v != null) setState(() => onChanged(v));
      },
      trailing: value == null
          ? const Icon(Icons.add)
          : IconButton(tooltip: 'Remove', icon: const Icon(Icons.clear), onPressed: () => setState(() => onChanged(null))),
    );
  }

  @override
  Widget build(BuildContext context) {
    context.watch<AppStore>();
    final others = isNew ? <Occasion>[] : store.occasionsFor(person.id).where((o) => o.type == OccasionType.other).toList();
    final history = isNew ? const [] : store.wishesFor(person.id);

    return Scaffold(
      appBar: AppBar(
        title: Text(isNew ? 'Add person' : person.name),
        actions: [
          IconButton(
            tooltip: favourite ? 'Unfavourite' : 'Favourite',
            icon: Icon(favourite ? Icons.star : Icons.star_border, color: favourite ? Colors.amber : null),
            onPressed: () => setState(() => favourite = !favourite),
          ),
          if (!isNew) IconButton(tooltip: 'Delete', icon: const Icon(Icons.delete_outline), onPressed: _delete),
        ],
      ),
      body: Form(
        key: form,
        child: ListView(padding: const EdgeInsets.symmetric(vertical: 8), children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(children: [
              TextFormField(
                controller: name,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(labelText: 'Name', prefixIcon: Icon(Icons.person)),
                validator: (v) => (v ?? '').trim().isEmpty ? 'Enter a name' : null,
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: phone,
                keyboardType: TextInputType.phone,
                decoration: InputDecoration(
                  labelText: 'WhatsApp number',
                  helperText: 'Without a + the country code +${store.settings.countryCode} is added',
                  prefixIcon: const Icon(Icons.phone),
                ),
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                initialValue: relation,
                decoration: const InputDecoration(labelText: 'Relation', prefixIcon: Icon(Icons.people)),
                items: [for (final r in relations) DropdownMenuItem(value: r, child: Text(r))],
                onChanged: (v) => setState(() => relation = v ?? 'Other'),
              ),
            ]),
          ),
          const SectionHeader('Dates'),
          _dateTile('Birthday', '🎂', birthday, (v) => birthday = v),
          _dateTile('Anniversary', '💐', anniversary, (v) => anniversary = v),
          for (final o in others)
            ListTile(
              leading: CircleAvatar(child: Text(o.type.emoji)),
              title: Text(store.labelFor(o)),
              subtitle: Text('${formatDayMonth(o.month, o.day)}${o.recurring ? ' · every year' : ' ${o.year}'}'),
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => OccasionScreen(occasion: o))),
            ),
          ListTile(
            leading: const CircleAvatar(child: Icon(Icons.add)),
            title: const Text('Add another occasion'),
            subtitle: const Text('Graduation, work anniversary, exam day…'),
            onTap: () async {
              if (!await _save(pop: false)) return;
              if (!context.mounted) return;
              await Navigator.push(context, MaterialPageRoute(builder: (_) => OccasionScreen(personId: person.id)));
              setState(() {});
            },
          ),
          const SectionHeader('Gift ideas & notes'),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: TextField(
              controller: notes,
              minLines: 2,
              maxLines: 6,
              decoration: const InputDecoration(
                hintText: 'Loves dark chocolate, size M, wants a Kindle…',
                border: OutlineInputBorder(),
              ),
            ),
          ),
          if (history.isNotEmpty) ...[
            const SectionHeader('Wish history'),
            for (final w in history.take(20))
              ListTile(
                dense: true,
                leading: const Icon(Icons.check_circle, color: whatsappGreen),
                title: Text(w.label),
                subtitle: Text(w.message, maxLines: 2, overflow: TextOverflow.ellipsis),
                trailing: Text(DateFormat('d MMM yy').format(w.at)),
              ),
          ],
          const SizedBox(height: 100),
        ]),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(children: [
            if (!isNew)
              Expanded(
                child: OutlinedButton.icon(
                  icon: const Icon(Icons.chat, color: whatsappGreen),
                  label: const Text('Message'),
                  onPressed: () async {
                    if (!await _save(pop: false)) return;
                    if (!context.mounted) return;
                    final today = occurrencesOn(store.occasionsFor(person.id), DateTime.now());
                    await showSendWishSheet(
                      context,
                      person: person,
                      occasion: today.isNotEmpty ? today.first.occasion : null,
                      on: DateTime.now(),
                    );
                  },
                ),
              ),
            if (!isNew) const SizedBox(width: 12),
            Expanded(child: FilledButton.icon(icon: const Icon(Icons.save), label: const Text('Save'), onPressed: _save)),
          ]),
        ),
      ),
    );
  }
}
