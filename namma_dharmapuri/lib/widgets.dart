import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import 'config.dart';
import 'models.dart';
import 'repository.dart';
import 'screens/place_detail_screen.dart';

/// Makes the [Repository] available to every screen and rebuilds dependents
/// whenever it changes.
class RepoScope extends InheritedNotifier<Repository> {
  const RepoScope({super.key, required Repository repo, required super.child})
      : super(notifier: repo);

  static Repository of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<RepoScope>()!.notifier!;
}

// ---------------------------------------------------------------- actions

Future<void> _open(BuildContext context, Uri uri) async {
  final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
  if (!ok && context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No app available to open this.')));
  }
}

String _dialable(String phone) {
  // Some entries hold several numbers ("04342-260085 / 98xxxx"); use the first.
  final first = phone.split(RegExp(r'[,/;]|\bor\b')).first;
  return first.replaceAll(RegExp(r'[^0-9+]'), '');
}

Future<void> callNumber(BuildContext context, String phone) =>
    _open(context, Uri(scheme: 'tel', path: _dialable(phone)));

Future<void> openDirections(BuildContext context, Place p) {
  final q = [p.name, p.address ?? p.taluk, 'Dharmapuri']
      .whereType<String>()
      .join(', ');
  return _open(
      context,
      Uri.https('www.google.com', '/maps/search/', {'api': '1', 'query': q}));
}

Future<void> openWeb(BuildContext context, String url) =>
    _open(context, Uri.parse(url));

String placeWebUrl(Place p) => '${AppConfig.website}/place/${p.slug}';

Future<void> sharePlace(Place p) {
  final lines = [
    p.name,
    if (p.subcategory != null) p.subcategory!,
    if (p.address != null) p.address!,
    if (p.phone != null) 'Phone: ${p.phone}',
    placeWebUrl(p),
    '',
    'Shared from the ${AppConfig.appName} app',
  ];
  return SharePlus.instance.share(ShareParams(text: lines.join('\n')));
}

Future<void> shareJob(Job j) {
  final lines = [
    'Job: ${j.title}',
    if (j.businessName != null) j.businessName!,
    if (j.salary != null) 'Salary: ₹${j.salary}',
    if (j.taluk != null) 'Location: ${j.taluk}',
    if (j.phone != null) 'Contact: ${j.phone}',
    '${AppConfig.website}/jobs',
    '',
    'Shared from the ${AppConfig.appName} app',
  ];
  return SharePlus.instance.share(ShareParams(text: lines.join('\n')));
}

void openPlace(BuildContext context, Place p) => Navigator.of(context).push(
    MaterialPageRoute(builder: (_) => PlaceDetailScreen(placeId: p.id)));

// ---------------------------------------------------------------- widgets

class CategoryBadge extends StatelessWidget {
  final CategoryInfo info;
  final double size;
  const CategoryBadge({super.key, required this.info, this.size = 48});

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: info.color.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(size * 0.3),
        ),
        child: Icon(info.icon, color: info.color, size: size * 0.52),
      );
}

class PlaceThumb extends StatelessWidget {
  final Place place;
  final double size;
  const PlaceThumb({super.key, required this.place, this.size = 64});

  @override
  Widget build(BuildContext context) {
    final info = categoryById(place.category);
    final img = place.image;
    if (img == null) return CategoryBadge(info: info, size: size);
    return ClipRRect(
      borderRadius: BorderRadius.circular(size * 0.22),
      child: Image.network(
        img.url,
        width: size,
        height: size,
        fit: BoxFit.cover,
        cacheWidth: (size * 3).round(),
        errorBuilder: (_, _, _) => CategoryBadge(info: info, size: size),
        loadingBuilder: (c, child, progress) => progress == null
            ? child
            : CategoryBadge(info: info, size: size),
      ),
    );
  }
}

class PlaceTile extends StatelessWidget {
  final Place place;
  const PlaceTile({super.key, required this.place});

  @override
  Widget build(BuildContext context) {
    final repo = RepoScope.of(context);
    final theme = Theme.of(context);
    final subtitle = [place.subcategory, place.taluk]
        .whereType<String>()
        .join(' · ');
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => openPlace(context, place),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              PlaceThumb(place: place),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      Expanded(
                        child: Text(place.name,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleMedium
                                ?.copyWith(fontWeight: FontWeight.w600)),
                      ),
                      if (place.isFeatured) const FeaturedChip(),
                    ]),
                    if (subtitle.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant)),
                    ],
                    if (place.address != null) ...[
                      const SizedBox(height: 2),
                      Text(place.address!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall),
                    ],
                  ],
                ),
              ),
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    tooltip: repo.isFavourite(place.id) ? 'Remove from saved' : 'Save',
                    icon: Icon(repo.isFavourite(place.id)
                        ? Icons.bookmark_rounded
                        : Icons.bookmark_border_rounded),
                    onPressed: () => repo.toggleFavourite(place.id),
                  ),
                  if (place.phone != null)
                    IconButton(
                      tooltip: 'Call',
                      icon: const Icon(Icons.call_rounded),
                      onPressed: () => callNumber(context, place.phone!),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class FeaturedChip extends StatelessWidget {
  const FeaturedChip({super.key});
  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(left: 6),
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        decoration: BoxDecoration(
          color: const Color(0xFFE0A526).withValues(alpha: 0.2),
          borderRadius: BorderRadius.circular(6),
        ),
        child: const Text('Featured',
            style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: Color(0xFF9A6A00))),
      );
}

class PlaceList extends StatelessWidget {
  final List<Place> places;
  final Widget? header;
  final String emptyText;
  const PlaceList(
      {super.key,
      required this.places,
      this.header,
      this.emptyText = 'Nothing here yet.'});

  @override
  Widget build(BuildContext context) {
    final repo = RepoScope.of(context);
    return RefreshIndicator(
      onRefresh: repo.refresh,
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        itemCount: places.length + 1,
        separatorBuilder: (_, _) => const SizedBox(height: 10),
        itemBuilder: (context, i) {
          if (i == 0) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ?header,
                if (places.isEmpty)
                  EmptyState(
                      icon: Icons.search_off_rounded,
                      text: repo.loading ? 'Loading…' : emptyText),
              ],
            );
          }
          return PlaceTile(place: places[i - 1]);
        },
      ),
    );
  }
}

class EmptyState extends StatelessWidget {
  final IconData icon;
  final String text;
  final Widget? action;
  const EmptyState(
      {super.key, required this.icon, required this.text, this.action});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 24),
        child: Column(
          children: [
            Icon(icon, size: 48, color: Theme.of(context).colorScheme.outline),
            const SizedBox(height: 12),
            Text(text,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyLarge),
            if (action != null) ...[const SizedBox(height: 16), action!],
          ],
        ),
      );
}

class AreaChips extends StatelessWidget {
  final String? selected;
  final ValueChanged<String?> onSelected;
  final Map<String, int>? counts;
  const AreaChips(
      {super.key, required this.selected, required this.onSelected, this.counts});

  @override
  Widget build(BuildContext context) {
    final areas = AppConfig.areas
        .where((a) => counts == null || (counts![a] ?? 0) > 0)
        .toList();
    return SizedBox(
      height: 44,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        children: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ChoiceChip(
              label: const Text('All areas'),
              selected: selected == null,
              onSelected: (_) => onSelected(null),
            ),
          ),
          for (final a in areas)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                label: Text(counts == null ? a : '$a (${counts![a]})'),
                selected: selected == a,
                onSelected: (_) => onSelected(selected == a ? null : a),
              ),
            ),
        ],
      ),
    );
  }
}

class SyncBanner extends StatelessWidget {
  const SyncBanner({super.key});
  @override
  Widget build(BuildContext context) {
    final repo = RepoScope.of(context);
    if (repo.error == null) return const SizedBox.shrink();
    return MaterialBanner(
      content: Text(repo.error!),
      leading: const Icon(Icons.cloud_off_rounded),
      actions: [
        TextButton(onPressed: repo.refresh, child: const Text('Retry')),
      ],
    );
  }
}
