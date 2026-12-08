import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/dates.dart';
import '../core/messages.dart';
import '../core/models.dart';
import '../data/store.dart';
import '../widgets/common.dart';

Future<void> showSendWishSheet(BuildContext context, {Occasion? occasion, Person? person, DateTime? on}) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => SendWishSheet(occasion: occasion, person: person, on: on),
  );
}

/// Opens WhatsApp with [text] for [phone] (or the chat picker if empty).
Future<bool> openWhatsApp(BuildContext context, String phone, String text) async {
  final ok = await launchUrl(whatsappUri(phone, text), mode: LaunchMode.externalApplication);
  if (!ok && context.mounted) toast(context, 'Could not open WhatsApp. Is it installed?');
  return ok;
}

class SendWishSheet extends StatefulWidget {
  final Occasion? occasion;
  final Person? person;
  final DateTime? on;
  const SendWishSheet({super.key, this.occasion, this.person, this.on});

  @override
  State<SendWishSheet> createState() => _SendWishSheetState();
}

class _SendWishSheetState extends State<SendWishSheet> {
  late final AppStore store;
  late final TextEditingController message;
  late final TextEditingController phone;
  Person? person;
  String? lang;
  String tone = 'any';

  @override
  void initState() {
    super.initState();
    store = context.read<AppStore>();
    person = widget.person ?? store.personById(widget.occasion?.personId);
    lang = store.settings.lang;
    tone = store.settings.tone;
    phone = TextEditingController(text: person?.phone ?? '');
    message = TextEditingController(text: store.suggestMessage(widget.occasion, person, on: widget.on));
  }

  @override
  void dispose() {
    message.dispose();
    phone.dispose();
    super.dispose();
  }

  Map<String, String?> get ctx => store.contextFor(widget.occasion, person, on: widget.on);

  List<String> get suggestions => store
      .templatesFor(widget.occasion?.type, ctx, lang: lang, tone: tone)
      .map((t) => store.withSignature(fillTemplate(t.text, ctx)))
      .toList();

  void shuffle() => setState(() => message.text = store.suggestMessage(widget.occasion, person, lang: lang, tone: tone, on: widget.on));

  String get label => widget.occasion != null ? store.labelFor(widget.occasion!) : (person?.name ?? 'Message');

  Future<void> _afterSend(String channel) async {
    // Save a phone number typed here so next time it's one tap.
    if (person != null && phone.text.trim().isNotEmpty && phone.text.trim() != person!.phone) {
      person!.phone = phone.text.trim();
      await store.upsertPerson(person!);
    }
    await store.logWish(occasion: widget.occasion, person: person, label: label, message: message.text);
    if (mounted) {
      Navigator.pop(context);
      toast(context, 'Marked as wished via $channel 🎉');
    }
  }

  Future<void> sendWhatsApp({bool pickChat = false}) async {
    final number = pickChat ? '' : normalizePhone(phone.text, store.settings.countryCode);
    if (!pickChat && number.isEmpty) {
      toast(context, 'Add a phone number, or use “Pick chat / group”.');
      return;
    }
    if (await openWhatsApp(context, number, message.text)) await _afterSend('WhatsApp');
  }

  @override
  Widget build(BuildContext context) {
    final o = widget.occasion;
    final theme = Theme.of(context);
    final years = o != null && widget.on != null ? yearsOn(o, widget.on!) : null;
    final info = <String>[
      if (o != null) formatDayMonth(o.month, o.day),
      if (years != null && o?.type == OccasionType.birthday) 'turns $years',
      if (years != null && o?.type == OccasionType.anniversary) '${ordinal(years)} anniversary',
      if (o?.type == OccasionType.birthday) zodiac(o!.month, o.day),
    ];
    final ms = o != null ? milestone(o.type, years) : null;
    final sugg = suggestions;

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Avatar(person?.name ?? label, radius: 26, badge: o?.type.emoji),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(label, style: theme.textTheme.titleMedium),
                if (info.isNotEmpty) Text(info.join(' · '), style: theme.textTheme.bodySmall),
                if (ms != null) Text('⭐ $ms', style: TextStyle(color: theme.colorScheme.tertiary)),
              ]),
            ),
          ]),
          if (person?.notes.isNotEmpty == true) ...[
            const SizedBox(height: 12),
            Card(
              margin: EdgeInsets.zero,
              color: theme.colorScheme.secondaryContainer,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Text('🎁 ${person!.notes}', style: TextStyle(color: theme.colorScheme.onSecondaryContainer)),
              ),
            ),
          ],
          const SizedBox(height: 16),
          TextField(
            controller: phone,
            keyboardType: TextInputType.phone,
            decoration: InputDecoration(
              labelText: 'WhatsApp number',
              hintText: 'e.g. 98765 43210 (country code +${store.settings.countryCode} added)',
              prefixIcon: const Icon(Icons.phone),
              border: const OutlineInputBorder(),
              isDense: true,
            ),
          ),
          const SizedBox(height: 12),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(children: [
              for (final e in {null: 'All', ...languages}.entries)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(
                    label: Text(e.value),
                    selected: lang == e.key,
                    onSelected: (_) => setState(() => lang = e.key),
                  ),
                ),
            ]),
          ),
          const SizedBox(height: 4),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(children: [
              for (final e in {'any': 'Any tone', ...tones}.entries)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(
                    label: Text(e.value),
                    selected: tone == e.key,
                    onSelected: (_) => setState(() => tone = e.key),
                  ),
                ),
            ]),
          ),
          if (sugg.isNotEmpty) ...[
            const SizedBox(height: 8),
            SizedBox(
              height: 96,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: sugg.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (_, i) => SizedBox(
                  width: 230,
                  child: Card(
                    margin: EdgeInsets.zero,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () => setState(() => message.text = sugg[i]),
                      child: Padding(
                        padding: const EdgeInsets.all(10),
                        child: Text(sugg[i], maxLines: 4, overflow: TextOverflow.ellipsis, style: theme.textTheme.bodySmall),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
          const SizedBox(height: 12),
          TextField(
            controller: message,
            minLines: 4,
            maxLines: 10,
            decoration: InputDecoration(
              labelText: 'Message',
              border: const OutlineInputBorder(),
              suffixIcon: IconButton(tooltip: 'Another suggestion', icon: const Icon(Icons.shuffle), onPressed: shuffle),
            ),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: whatsappGreen,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 14),
            ),
            onPressed: () => sendWhatsApp(),
            icon: const Icon(Icons.chat),
            label: Text(person != null ? 'Send to ${firstName(person!.name)} on WhatsApp' : 'Send on WhatsApp'),
          ),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, alignment: WrapAlignment.center, children: [
            OutlinedButton.icon(
              onPressed: () => sendWhatsApp(pickChat: true),
              icon: const Icon(Icons.group),
              label: const Text('Pick chat / group'),
            ),
            OutlinedButton.icon(
              onPressed: () async {
                await SharePlus.instance.share(ShareParams(text: message.text));
                await _afterSend('share');
              },
              icon: const Icon(Icons.share),
              label: const Text('Share'),
            ),
            OutlinedButton.icon(
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: message.text));
                if (context.mounted) toast(context, 'Copied');
              },
              icon: const Icon(Icons.copy),
              label: const Text('Copy'),
            ),
            if (o != null && !store.wishedFor(o, widget.on ?? DateTime.now()))
              TextButton(onPressed: () => _afterSend('another way'), child: const Text('I wished already')),
          ]),
        ]),
      ),
    );
  }
}
