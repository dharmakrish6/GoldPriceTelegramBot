import 'package:material_ui/material_ui.dart';

import '../config.dart';
import '../widgets.dart';

class AreaScreen extends StatefulWidget {
  final String area;
  const AreaScreen({super.key, required this.area});

  @override
  State<AreaScreen> createState() => _AreaScreenState();
}

class _AreaScreenState extends State<AreaScreen> {
  String? _category;

  @override
  Widget build(BuildContext context) {
    final repo = RepoScope.of(context);
    final all = repo.byArea(widget.area);
    final present = categories
        .where((c) => all.any((p) => p.category == c.id))
        .toList();
    final items =
        all.where((p) => _category == null || p.category == _category).toList();

    return Scaffold(
      appBar: AppBar(title: Text(widget.area)),
      body: Column(
        children: [
          SizedBox(
            height: 44,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: const Text('All'),
                    selected: _category == null,
                    onSelected: (_) => setState(() => _category = null),
                  ),
                ),
                for (final c in present)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      avatar: Icon(c.icon, size: 18, color: c.color),
                      label: Text(c.label),
                      selected: _category == c.id,
                      onSelected: (_) => setState(
                          () => _category = _category == c.id ? null : c.id),
                    ),
                  ),
              ],
            ),
          ),
          Expanded(child: PlaceList(places: items)),
        ],
      ),
    );
  }
}
