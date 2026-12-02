import 'package:material_ui/material_ui.dart';

import '../config.dart';
import '../models.dart';
import '../widgets.dart';

class PlaceDetailScreen extends StatelessWidget {
  final String placeId;
  const PlaceDetailScreen({super.key, required this.placeId});

  @override
  Widget build(BuildContext context) {
    final repo = RepoScope.of(context);
    final place = repo.placeById(placeId);
    if (place == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const EmptyState(
            icon: Icons.location_off_rounded,
            text: 'This listing is no longer available.'),
      );
    }
    final info = categoryById(place.category);
    final theme = Theme.of(context);
    final fav = repo.isFavourite(place.id);
    final jobsHere = repo.jobs.where((j) => j.placeId == place.id).toList();

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            pinned: true,
            expandedHeight: place.image != null ? 240 : 0,
            actions: [
              IconButton(
                tooltip: fav ? 'Remove from saved' : 'Save',
                icon: Icon(fav ? Icons.bookmark_rounded : Icons.bookmark_border_rounded),
                onPressed: () => repo.toggleFavourite(place.id),
              ),
              IconButton(
                tooltip: 'Share',
                icon: const Icon(Icons.share_rounded),
                onPressed: () => sharePlace(place),
              ),
            ],
            flexibleSpace: place.image == null
                ? null
                : FlexibleSpaceBar(
                    background: Image.network(
                      place.image!.url,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) =>
                          Container(color: info.color.withValues(alpha: 0.14)),
                    ),
                  ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
            sliver: SliverList.list(children: [
              Row(children: [
                CategoryBadge(info: info, size: 36),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    [info.label, place.subcategory].whereType<String>().join(' · '),
                    style: theme.textTheme.labelLarge
                        ?.copyWith(color: info.color, fontWeight: FontWeight.w600),
                  ),
                ),
                if (place.isFeatured) const FeaturedChip(),
              ]),
              const SizedBox(height: 12),
              Text(place.name,
                  style: theme.textTheme.headlineSmall
                      ?.copyWith(fontWeight: FontWeight.w800)),
              if (place.image?.credit != null) ...[
                const SizedBox(height: 4),
                Text(
                  [place.image!.credit, place.image!.license]
                      .whereType<String>()
                      .join(' · '),
                  style: theme.textTheme.bodySmall
                      ?.copyWith(color: theme.colorScheme.outline),
                ),
              ],
              const SizedBox(height: 16),
              Row(children: [
                if (place.phone != null)
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: () => callNumber(context, place.phone!),
                      icon: const Icon(Icons.call_rounded),
                      label: const Text('Call'),
                    ),
                  ),
                if (place.phone != null) const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => openDirections(context, place),
                    icon: const Icon(Icons.directions_rounded),
                    label: const Text('Directions'),
                  ),
                ),
              ]),
              const SizedBox(height: 16),
              if (place.description != null)
                _InfoCard(
                    icon: Icons.notes_rounded,
                    title: 'About',
                    body: place.description!),
              if (place.address != null || place.taluk != null)
                _InfoCard(
                  icon: Icons.location_on_rounded,
                  title: 'Address',
                  body: place.address ?? place.taluk!,
                  onTap: () => openDirections(context, place),
                ),
              if (place.phone != null)
                _InfoCard(
                  icon: Icons.phone_rounded,
                  title: 'Phone',
                  body: place.phone!,
                  onTap: () => callNumber(context, place.phone!),
                ),
              if (place.howToReach != null)
                _InfoCard(
                    icon: Icons.alt_route_rounded,
                    title: 'How to reach',
                    body: place.howToReach!),
              if (place.type != null)
                _InfoCard(
                    icon: Icons.label_rounded, title: 'Type', body: place.type!),
              if (jobsHere.isNotEmpty)
                _InfoCard(
                  icon: Icons.work_rounded,
                  title: 'Hiring now',
                  body: jobsHere.map((Job j) => '• ${j.title}').join('\n'),
                ),
              const SizedBox(height: 8),
              TextButton.icon(
                onPressed: () => openWeb(context, placeWebUrl(place)),
                icon: const Icon(Icons.open_in_new_rounded, size: 18),
                label: const Text('View on mydharmapuri.com'),
              ),
              TextButton.icon(
                onPressed: () => openWeb(
                    context,
                    'mailto:${AppConfig.supportEmail}'
                    '?subject=${Uri.encodeComponent('Correction: ${place.name}')}'
                    '&body=${Uri.encodeComponent('Listing: ${placeWebUrl(place)}\n\nWhat should be corrected?\n')}'),
                icon: const Icon(Icons.flag_outlined, size: 18),
                label: const Text('Report wrong details'),
              ),
            ]),
          ),
        ],
      ),
    );
  }
}

class _InfoCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String body;
  final VoidCallback? onTap;
  const _InfoCard(
      {required this.icon, required this.title, required this.body, this.onTap});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(icon, color: theme.colorScheme.primary),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title,
                          style: theme.textTheme.labelMedium
                              ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
                      const SizedBox(height: 2),
                      SelectableText(body, style: theme.textTheme.bodyLarge),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
