import 'package:device_calendar_plus/device_calendar_plus.dart' as dc;
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/dates.dart';
import '../core/models.dart';
import '../data/store.dart';
import '../services/importers.dart';
import '../widgets/common.dart';

class ImportScreen extends StatefulWidget {
  const ImportScreen({super.key});
  @override
  State<ImportScreen> createState() => _ImportScreenState();
}

class _ImportScreenState extends State<ImportScreen> {
  bool busy = false;

  Future<void> _run(Future<List<ImportCandidate>?> Function() load, String title, {bool fromIcs = false}) async {
    setState(() => busy = true);
    try {
      final items = await load();
      if (!mounted || items == null) return;
      if (items.isEmpty) {
        toast(context, 'Nothing to import was found.');
        return;
      }
      await Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => ImportPreviewScreen(title: title, items: items, offerStartYear: fromIcs)),
      );
    } catch (e) {
      if (mounted) {
        showDialog(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Import failed'),
            content: Text('$e'),
            actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('OK'))],
          ),
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _fromCalendar() async {
    await _run(() async {
      final cals = await Importers.deviceCalendars();
      if (!mounted) return null;
      final chosen = await showDialog<List<dc.Calendar>>(
        context: context,
        builder: (_) => _CalendarPicker(cals),
      );
      if (chosen == null || chosen.isEmpty) return null;
      return Importers.fromDeviceCalendars(chosen);
    }, 'From phone calendar');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Import')),
      body: Stack(children: [
        ListView(padding: const EdgeInsets.all(12), children: [
          _Option(
            icon: Icons.calendar_month,
            title: 'Phone calendar',
            subtitle: 'Google / Samsung / iCloud / Outlook calendars on this phone, including the '
                '“Birthdays” calendar. Reads the next 12 months; birthdays & anniversaries are detected automatically.',
            onTap: busy ? null : _fromCalendar,
          ),
          _Option(
            icon: Icons.contacts,
            title: 'Phone contacts',
            subtitle: 'Imports birthdays, anniversaries and WhatsApp numbers saved in your contacts.',
            onTap: busy ? null : () => _run(Importers.fromDeviceContacts, 'From contacts'),
          ),
          _Option(
            icon: Icons.upload_file,
            title: 'Calendar or contacts file',
            subtitle: '.ics (Google Calendar → Settings → Export, Outlook, Apple) or .vcf (contacts export).',
            onTap: busy ? null : () => _run(Importers.fromFile, 'From file', fromIcs: true),
          ),
          const SizedBox(height: 12),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 8),
            child: Text(
              'Tip: Google Calendar has a built-in “Birthdays” calendar filled from your Google Contacts. '
              'Turn it on in Google Calendar, then import from the phone calendar here.',
            ),
          ),
        ]),
        if (busy) const Center(child: CircularProgressIndicator()),
      ]),
    );
  }
}

class _Option extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;
  const _Option({required this.icon, required this.title, required this.subtitle, this.onTap});
  @override
  Widget build(BuildContext context) => Card(
        child: ListTile(
          contentPadding: const EdgeInsets.all(12),
          leading: CircleAvatar(child: Icon(icon)),
          title: Text(title),
          subtitle: Text(subtitle),
          trailing: const Icon(Icons.chevron_right),
          onTap: onTap,
        ),
      );
}

class _CalendarPicker extends StatefulWidget {
  final List<dc.Calendar> calendars;
  const _CalendarPicker(this.calendars);
  @override
  State<_CalendarPicker> createState() => _CalendarPickerState();
}

class _CalendarPickerState extends State<_CalendarPicker> {
  late final Set<String> selected = widget.calendars.map((c) => c.id).toSet();

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Choose calendars'),
        content: SizedBox(
          width: double.maxFinite,
          child: ListView(shrinkWrap: true, children: [
            for (final c in widget.calendars)
              CheckboxListTile(
                value: selected.contains(c.id),
                title: Text(c.name),
                subtitle: c.accountName != null ? Text(c.accountName!) : null,
                secondary: CircleAvatar(radius: 8, backgroundColor: c.color ?? Colors.grey),
                onChanged: (v) => setState(() => v! ? selected.add(c.id) : selected.remove(c.id)),
              ),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          FilledButton(
            onPressed: () => Navigator.pop(context, widget.calendars.where((c) => selected.contains(c.id)).toList()),
            child: const Text('Continue'),
          ),
        ],
      );
}

/// Shows what was found; the user picks what to import.
class ImportPreviewScreen extends StatefulWidget {
  final String title;
  final List<ImportCandidate> items;
  final bool offerStartYear;
  const ImportPreviewScreen({super.key, required this.title, required this.items, this.offerStartYear = false});
  @override
  State<ImportPreviewScreen> createState() => _ImportPreviewScreenState();
}

class _ImportPreviewScreenState extends State<ImportPreviewScreen> {
  bool useStartYear = false;
  bool saving = false;

  @override
  Widget build(BuildContext context) {
    final items = widget.items;
    final count = items.where((i) => i.selected).length;
    final hasStartYears = widget.offerStartYear && items.any((i) => i.startYear != null && i.type != OccasionType.other);

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title),
        actions: [
          TextButton(
            onPressed: () => setState(() {
              final all = items.every((i) => i.selected);
              for (final i in items) {
                i.selected = !all;
              }
            }),
            child: Text(items.every((i) => i.selected) ? 'None' : 'All'),
          ),
        ],
      ),
      body: ListView(children: [
        if (hasStartYears)
          SwitchListTile(
            title: const Text('Use the event’s start year as birth/wedding year'),
            subtitle: const Text('Turn on if the calendar entries were created on the actual date, to show ages.'),
            value: useStartYear,
            onChanged: (v) => setState(() => useStartYear = v),
          ),
        for (final c in items)
          CheckboxListTile(
            value: c.selected,
            onChanged: (v) => setState(() => c.selected = v!),
            secondary: CircleAvatar(child: Text(c.type?.emoji ?? '👤')),
            title: Text(c.title, maxLines: 1, overflow: TextOverflow.ellipsis),
            subtitle: Text([
              if (c.type != null) '${formatDayMonth(c.month, c.day)}${c.year != null ? ' ${c.year}' : ''}',
              if (c.type != null) (c.recurring ? 'yearly' : 'one-time'),
              if (c.personName.isNotEmpty && c.type != null && c.type != OccasionType.other) '→ ${c.personName}',
              if (c.subtitle.isNotEmpty) c.subtitle,
            ].join(' · ')),
          ),
        const SizedBox(height: 80),
      ]),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: FilledButton.icon(
            onPressed: count == 0 || saving
                ? null
                : () async {
                    setState(() => saving = true);
                    final store = context.read<AppStore>();
                    final (people, occasions) = await Importers.commit(store, items, useStartYear: useStartYear);
                    if (!context.mounted) return;
                    toast(context, 'Imported $occasions occasions · $people new people');
                    Navigator.of(context).popUntil((r) => r.isFirst);
                  },
            icon: const Icon(Icons.download_done),
            label: Text('Import $count'),
          ),
        ),
      ),
    );
  }
}
