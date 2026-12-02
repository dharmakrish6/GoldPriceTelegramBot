import 'package:material_ui/material_ui.dart';

import '../config.dart';
import '../widgets.dart';

class CategoryScreen extends StatefulWidget {
  final CategoryInfo category;
  const CategoryScreen({super.key, required this.category});

  @override
  State<CategoryScreen> createState() => _CategoryScreenState();
}

class _CategoryScreenState extends State<CategoryScreen> {
  String? _area;
  String? _sub;

  @override
  Widget build(BuildContext context) {
    final repo = RepoScope.of(context);
    final all = repo.byCategory(widget.category.id);
    final areaCounts = <String, int>{};
    for (final p in all) {
      if (p.taluk != null) areaCounts[p.taluk!] = (areaCounts[p.taluk!] ?? 0) + 1;
    }
    final subs = all.map((p) => p.subcategory).whereType<String>().toSet().toList()
      ..sort();
    final items = all
        .where((p) =>
            (_area == null || p.taluk == _area) &&
            (_sub == null || p.subcategory == _sub))
        .toList();

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.category.label),
      ),
      body: Column(
        children: [
          AreaChips(
              selected: _area,
              counts: areaCounts,
              onSelected: (a) => setState(() => _area = a)),
          if (subs.length > 1)
            SizedBox(
              height: 44,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                children: [
                  for (final s in subs)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: FilterChip(
                        label: Text(s),
                        selected: _sub == s,
                        onSelected: (_) =>
                            setState(() => _sub = _sub == s ? null : s),
                      ),
                    ),
                ],
              ),
            ),
          Expanded(
            child: PlaceList(
              places: items,
              emptyText: 'No ${widget.category.label.toLowerCase()} match these filters.',
            ),
          ),
        ],
      ),
    );
  }
}
