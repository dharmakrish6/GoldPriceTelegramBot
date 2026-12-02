import 'package:material_ui/material_ui.dart';

import '../config.dart';
import '../widgets.dart';

class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final repo = RepoScope.of(context);
    final synced = repo.lastSynced;

    return Scaffold(
      appBar: AppBar(title: const Text('About')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
        children: [
          Center(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(22),
              child: Image.asset('assets/icon.png', width: 88, height: 88),
            ),
          ),
          const SizedBox(height: 12),
          Center(
            child: Text(AppConfig.appName,
                style: theme.textTheme.titleLarge
                    ?.copyWith(fontWeight: FontWeight.w800)),
          ),
          Center(child: Text('நம்ம தர்மபுரி', style: theme.textTheme.titleSmall)),
          const SizedBox(height: 16),
          Text(
            'Namma Dharmapuri is a local guide to restaurants, hotels, shops, '
            'local services, schools, colleges, places to visit and job openings '
            'in Dharmapuri district, Tamil Nadu. Listings come from the '
            'community directory at mydharmapuri.com.',
            style: theme.textTheme.bodyLarge,
          ),
          const SizedBox(height: 16),
          Card(
            color: theme.colorScheme.secondaryContainer,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.info_outline_rounded,
                      color: theme.colorScheme.onSecondaryContainer),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Disclaimer: Namma Dharmapuri is an independent, privately run '
                      'app. It is not affiliated with, endorsed by, or acting on behalf '
                      'of any government body or department. It does not provide '
                      'government services, medical services or medical advice. '
                      'Details such as phone numbers and addresses are provided by '
                      'businesses and the community and may change – please confirm '
                      'directly with the business.',
                      style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSecondaryContainer),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          ListTile(
            leading: const Icon(Icons.add_business_rounded),
            title: const Text('List your business'),
            subtitle: const Text('Add or update your shop on mydharmapuri.com'),
            onTap: () => openWeb(context, AppConfig.website),
          ),
          ListTile(
            leading: const Icon(Icons.mail_outline_rounded),
            title: const Text('Contact & feedback'),
            subtitle: const Text(AppConfig.supportEmail),
            onTap: () => openWeb(context,
                'mailto:${AppConfig.supportEmail}?subject=${Uri.encodeComponent('Namma Dharmapuri app feedback')}'),
          ),
          ListTile(
            leading: const Icon(Icons.privacy_tip_outlined),
            title: const Text('Privacy policy'),
            onTap: () => openWeb(context, AppConfig.privacyPolicyUrl),
          ),
          ListTile(
            leading: const Icon(Icons.description_outlined),
            title: const Text('Terms of use'),
            onTap: () => openWeb(context, AppConfig.termsUrl),
          ),
          ListTile(
            leading: const Icon(Icons.sync_rounded),
            title: const Text('Refresh listings'),
            subtitle: Text(repo.loading
                ? 'Refreshing…'
                : synced == null
                    ? 'Not synced yet'
                    : 'Last updated ${_fmt(synced)} · ${repo.places.length} places'),
            onTap: repo.refresh,
          ),
          ListTile(
            leading: const Icon(Icons.photo_outlined),
            title: const Text('Photo credits'),
            subtitle: const Text(
                'Some photos are representative images from Wikimedia Commons, '
                'credited on each listing under their CC licences.'),
          ),
          ListTile(
            leading: const Icon(Icons.code_rounded),
            title: const Text('Open-source licences'),
            onTap: () => showLicensePage(
                context: context, applicationName: AppConfig.appName),
          ),
        ],
      ),
    );
  }

  static String _fmt(DateTime d) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(d.day)}/${two(d.month)}/${d.year} ${two(d.hour)}:${two(d.minute)}';
  }
}
