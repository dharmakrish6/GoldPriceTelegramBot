import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../core/messages.dart';
import '../data/store.dart';
import '../services/notifications.dart';
import '../widgets/common.dart';
import 'broadcast_screen.dart';
import 'import_screen.dart';
import 'insights_screen.dart';
import 'privacy_screen.dart';
import 'templates_screen.dart';

class MoreScreen extends StatelessWidget {
  const MoreScreen({super.key});

  Future<String?> _ask(BuildContext context, String title, String initial, {TextInputType? type, String? hint}) {
    final ctrl = TextEditingController(text: initial);
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: TextField(controller: ctrl, autofocus: true, keyboardType: type, decoration: InputDecoration(hintText: hint)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, ctrl.text.trim()), child: const Text('Save')),
        ],
      ),
    );
  }

  Future<void> _backup(BuildContext context, AppStore store) async {
    final dir = await getTemporaryDirectory();
    final stamp = DateTime.now().toIso8601String().substring(0, 10);
    final file = File('${dir.path}/wishpal-backup-$stamp.json');
    await file.writeAsString(store.exportBackup());
    await SharePlus.instance.share(ShareParams(files: [XFile(file.path)], subject: 'WishPal backup $stamp'));
  }

  Future<void> _restore(BuildContext context, AppStore store) async {
    final files = await FilePicker.pickFiles(type: FileType.any);
    if (files.isEmpty) return;
    if (!context.mounted) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Restore backup?'),
        content: const Text('This replaces everything currently in WishPal with the backup.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Restore')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await store.restoreBackup(await files.first.xFile.readAsString());
      if (context.mounted) toast(context, 'Backup restored');
    } catch (e) {
      if (context.mounted) toast(context, 'Could not restore: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final s = store.settings;
    String two(int n) => n.toString().padLeft(2, '0');

    return Scaffold(
      appBar: AppBar(title: const Text('More')),
      body: ListView(padding: const EdgeInsets.only(bottom: 32), children: [
        const SectionHeader('Wishes'),
        ListTile(
          leading: const Icon(Icons.celebration),
          title: const Text('Festival greetings'),
          subtitle: const Text('Diwali, Pongal, New Year… to many people, personalised'),
          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const BroadcastScreen())),
        ),
        ListTile(
          leading: const Icon(Icons.insights),
          title: const Text('Insights'),
          subtitle: const Text('Wish rate, busiest month, upcoming milestones'),
          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const InsightsScreen())),
        ),
        ListTile(
          leading: const Icon(Icons.format_quote),
          title: const Text('Message templates'),
          subtitle: Text('${builtinTemplates.length} built-in · ${store.customTemplates.length} yours'),
          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const TemplatesScreen())),
        ),
        ListTile(
          leading: const Icon(Icons.download),
          title: const Text('Import'),
          subtitle: const Text('Phone calendar, contacts, .ics / .vcf files'),
          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ImportScreen())),
        ),

        const SectionHeader('You'),
        ListTile(
          leading: const Icon(Icons.badge),
          title: const Text('Your name'),
          subtitle: Text(s.senderName.isEmpty ? 'Used for greetings and {sender}' : s.senderName),
          onTap: () async {
            final v = await _ask(context, 'Your name', s.senderName);
            if (v != null) {
              s.senderName = v;
              await store.save();
            }
          },
        ),
        SwitchListTile(
          secondary: const Icon(Icons.draw),
          title: const Text('Sign messages with your name'),
          value: s.appendSignature,
          onChanged: (v) {
            s.appendSignature = v;
            store.save();
          },
        ),
        ListTile(
          leading: const Icon(Icons.flag),
          title: const Text('Default country code'),
          subtitle: Text('+${s.countryCode} is added to numbers saved without one'),
          onTap: () async {
            final v = await _ask(context, 'Country code', s.countryCode, type: TextInputType.number, hint: '91');
            final digits = v?.replaceAll(RegExp(r'\D'), '');
            if (digits != null && digits.isNotEmpty) {
              s.countryCode = digits;
              await store.save();
            }
          },
        ),
        ListTile(
          leading: const Icon(Icons.translate),
          title: const Text('Preferred language'),
          trailing: DropdownButton<String>(
            value: s.lang,
            underline: const SizedBox.shrink(),
            items: [for (final e in languages.entries) DropdownMenuItem(value: e.key, child: Text(e.value))],
            onChanged: (v) {
              s.lang = v!;
              store.save();
            },
          ),
        ),
        ListTile(
          leading: const Icon(Icons.mood),
          title: const Text('Preferred tone'),
          trailing: DropdownButton<String>(
            value: s.tone,
            underline: const SizedBox.shrink(),
            items: [
              for (final e in {'any': 'Any', ...tones}.entries) DropdownMenuItem(value: e.key, child: Text(e.value)),
            ],
            onChanged: (v) {
              s.tone = v!;
              store.save();
            },
          ),
        ),

        const SectionHeader('Reminders'),
        SwitchListTile(
          secondary: const Icon(Icons.notifications_active),
          title: const Text('Notifications'),
          subtitle: const Text('Get notified on the day so you can wish on time'),
          value: s.notificationsOn,
          onChanged: (v) async {
            if (v) await NotificationService.requestPermission();
            s.notificationsOn = v;
            await store.save();
          },
        ),
        ListTile(
          leading: const Icon(Icons.schedule),
          title: const Text('Notification time'),
          subtitle: Text('${two(s.notifyHour)}:${two(s.notifyMinute)}'),
          onTap: () async {
            final t = await showTimePicker(context: context, initialTime: TimeOfDay(hour: s.notifyHour, minute: s.notifyMinute));
            if (t != null) {
              s.notifyHour = t.hour;
              s.notifyMinute = t.minute;
              await store.save();
            }
          },
        ),
        ListTile(
          leading: const Icon(Icons.alarm_add),
          title: const Text('Early reminder'),
          trailing: DropdownButton<int>(
            value: s.remindDaysBefore,
            underline: const SizedBox.shrink(),
            items: const [
              DropdownMenuItem(value: 0, child: Text('Off')),
              DropdownMenuItem(value: 1, child: Text('1 day before')),
              DropdownMenuItem(value: 2, child: Text('2 days before')),
              DropdownMenuItem(value: 3, child: Text('3 days before')),
              DropdownMenuItem(value: 7, child: Text('1 week before')),
            ],
            onChanged: (v) {
              s.remindDaysBefore = v!;
              store.save();
            },
          ),
        ),
        ListTile(
          leading: const Icon(Icons.view_agenda),
          title: const Text('Show upcoming for'),
          trailing: DropdownButton<int>(
            value: s.upcomingDays,
            underline: const SizedBox.shrink(),
            items: const [
              DropdownMenuItem(value: 7, child: Text('7 days')),
              DropdownMenuItem(value: 30, child: Text('30 days')),
              DropdownMenuItem(value: 60, child: Text('60 days')),
              DropdownMenuItem(value: 90, child: Text('90 days')),
              DropdownMenuItem(value: 365, child: Text('1 year')),
            ],
            onChanged: (v) {
              s.upcomingDays = v!;
              store.save();
            },
          ),
        ),
        ListTile(
          leading: const Icon(Icons.notification_add),
          title: const Text('Send a test notification'),
          onTap: () async {
            await NotificationService.requestPermission();
            await NotificationService.showTest(store);
          },
        ),

        const SectionHeader('Appearance'),
        ListTile(
          leading: const Icon(Icons.dark_mode),
          title: const Text('Theme'),
          trailing: DropdownButton<String>(
            value: s.themeMode,
            underline: const SizedBox.shrink(),
            items: const [
              DropdownMenuItem(value: 'system', child: Text('System')),
              DropdownMenuItem(value: 'light', child: Text('Light')),
              DropdownMenuItem(value: 'dark', child: Text('Dark')),
            ],
            onChanged: (v) {
              s.themeMode = v!;
              store.save();
            },
          ),
        ),

        const SectionHeader('Your data'),
        ListTile(
          leading: const Icon(Icons.backup),
          title: const Text('Back up'),
          subtitle: const Text('Save a .json file to Drive, email or WhatsApp'),
          onTap: () => _backup(context, store),
        ),
        ListTile(
          leading: const Icon(Icons.restore),
          title: const Text('Restore from backup'),
          onTap: () => _restore(context, store),
        ),
        ListTile(
          leading: Icon(Icons.delete_forever, color: Theme.of(context).colorScheme.error),
          title: const Text('Delete all data'),
          onTap: () async {
            final ok = await showDialog<bool>(
              context: context,
              builder: (ctx) => AlertDialog(
                title: const Text('Delete everything?'),
                content: const Text('All people, occasions and wish history will be removed from this phone.'),
                actions: [
                  TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
                  FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Delete')),
                ],
              ),
            );
            if (ok == true) await store.clearAll();
          },
        ),
        ListTile(
          leading: const Icon(Icons.privacy_tip_outlined),
          title: const Text('Privacy policy'),
          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const PrivacyScreen())),
        ),
        const Padding(
          padding: EdgeInsets.all(16),
          child: Text(
            'WishPal keeps everything on your phone. Messages are sent through your own WhatsApp app: '
            'nothing is uploaded anywhere.',
            textAlign: TextAlign.center,
          ),
        ),
      ]),
    );
  }
}
