import 'package:material_ui/material_ui.dart';

import '../config.dart';
import '../models.dart';
import '../widgets.dart';
import 'area_screen.dart';
import 'category_screen.dart';

class HomeScreen extends StatelessWidget {
  final VoidCallback onOpenSearch;
  const HomeScreen({super.key, required this.onOpenSearch});

  @override
  Widget build(BuildContext context) {
    final repo = RepoScope.of(context);
    final theme = Theme.of(context);
    final featured = repo.featured();

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          onRefresh: repo.refresh,
          child: CustomScrollView(
            slivers: [
              SliverToBoxAdapter(child: _Header(onOpenSearch: onOpenSearch)),
              const SliverToBoxAdapter(child: SyncBanner()),
              if (!repo.hasData)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: repo.loading
                      ? const Center(child: CircularProgressIndicator())
                      : EmptyState(
                          icon: Icons.wifi_off_rounded,
                          text: repo.error ?? 'No listings yet.',
                          action: FilledButton.icon(
                            onPressed: repo.refresh,
                            icon: const Icon(Icons.refresh_rounded),
                            label: const Text('Try again'),
                          ),
                        ),
                )
              else ...[
                _sectionTitle(context, 'Browse categories'),
                SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  sliver: SliverGrid(
                    gridDelegate:
                        const SliverGridDelegateWithMaxCrossAxisExtent(
                      maxCrossAxisExtent: 200,
                      mainAxisExtent: 120,
                      crossAxisSpacing: 10,
                      mainAxisSpacing: 10,
                    ),
                    delegate: SliverChildListDelegate([
                      for (final c in categories)
                        if (repo.countFor(c.id) > 0)
                          _CategoryCard(info: c, count: repo.countFor(c.id)),
                    ]),
                  ),
                ),
                if (featured.isNotEmpty) ...[
                  _sectionTitle(context, 'Featured in Dharmapuri'),
                  SliverToBoxAdapter(
                    child: SizedBox(
                      height: 210,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        itemCount: featured.length,
                        separatorBuilder: (_, _) => const SizedBox(width: 12),
                        itemBuilder: (_, i) => _FeaturedCard(place: featured[i]),
                      ),
                    ),
                  ),
                ],
                _sectionTitle(context, 'Explore by area'),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final a in AppConfig.areas)
                          if (repo.byArea(a).isNotEmpty)
                            ActionChip(
                              avatar: const Icon(Icons.location_on_outlined, size: 18),
                              label: Text('$a  ${repo.byArea(a).length}'),
                              onPressed: () => Navigator.of(context).push(
                                  MaterialPageRoute(
                                      builder: (_) => AreaScreen(area: a))),
                            ),
                      ],
                    ),
                  ),
                ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 28, 16, 24),
                    child: Text(
                      'Pull down to refresh. Listings come from mydharmapuri.com.',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodySmall
                          ?.copyWith(color: theme.colorScheme.outline),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _sectionTitle(BuildContext context, String t) => SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 24, 16, 12),
          child: Text(t,
              style: Theme.of(context)
                  .textTheme
                  .titleLarge
                  ?.copyWith(fontWeight: FontWeight.w700)),
        ),
      );
}

class _Header extends StatelessWidget {
  final VoidCallback onOpenSearch;
  const _Header({required this.onOpenSearch});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: const LinearGradient(
          colors: [Color(0xFF133A2B), Color(0xFF1F5A43)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('நம்ம தர்மபுரி',
              style: theme.textTheme.titleSmall
                  ?.copyWith(color: const Color(0xFFE0A526))),
          const SizedBox(height: 2),
          Text(AppConfig.appName,
              style: theme.textTheme.headlineSmall?.copyWith(
                  color: Colors.white, fontWeight: FontWeight.w800)),
          const SizedBox(height: 4),
          Text('Food, shops, stays, services and places to visit',
              style: theme.textTheme.bodyMedium
                  ?.copyWith(color: Colors.white.withValues(alpha: 0.85))),
          const SizedBox(height: 16),
          Material(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: onOpenSearch,
              child: const Padding(
                padding: EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                child: Row(children: [
                  Icon(Icons.search_rounded, color: Color(0xFF133A2B)),
                  SizedBox(width: 10),
                  Text('Search biryani, gym, jewellery…',
                      style: TextStyle(color: Colors.black54)),
                ]),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CategoryCard extends StatelessWidget {
  final CategoryInfo info;
  final int count;
  const _CategoryCard({required this.info, required this.count});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.of(context).push(MaterialPageRoute(
            builder: (_) => CategoryScreen(category: info))),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CategoryBadge(info: info, size: 40),
              const Spacer(),
              Text(info.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleSmall
                      ?.copyWith(fontWeight: FontWeight.w700)),
              Text('${info.tamil} · $count',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall
                      ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
            ],
          ),
        ),
      ),
    );
  }
}

class _FeaturedCard extends StatelessWidget {
  final Place place;
  const _FeaturedCard({required this.place});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final info = categoryById(place.category);
    return SizedBox(
      width: 220,
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => openPlace(context, place),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                height: 120,
                width: double.infinity,
                child: place.image == null
                    ? Container(
                        color: info.color.withValues(alpha: 0.14),
                        child: Icon(info.icon, size: 48, color: info.color))
                    : Image.network(place.image!.url,
                        fit: BoxFit.cover,
                        cacheWidth: 660,
                        errorBuilder: (_, _, _) => Container(
                            color: info.color.withValues(alpha: 0.14),
                            child: Icon(info.icon, size: 48, color: info.color))),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
                child: Text(place.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleSmall
                        ?.copyWith(fontWeight: FontWeight.w700)),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 2, 12, 0),
                child: Text(
                    [place.subcategory ?? info.label, place.taluk]
                        .whereType<String>()
                        .join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
