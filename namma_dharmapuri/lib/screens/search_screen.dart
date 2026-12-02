import 'package:material_ui/material_ui.dart';

import '../widgets.dart';
import 'jobs_screen.dart';

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});
  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final _controller = TextEditingController();
  String _query = '';

  static const _suggestions = [
    'Biryani',
    'Vegetarian',
    'Gym',
    'Beauty parlour',
    'Jewellery',
    'Two-wheelers',
    'Mobile',
    'Resort',
    'Hogenakkal',
    'Engineering',
  ];

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _set(String q) {
    _controller.text = q;
    _controller.selection = TextSelection.collapsed(offset: q.length);
    setState(() => _query = q);
  }

  @override
  Widget build(BuildContext context) {
    final repo = RepoScope.of(context);
    final places = repo.searchPlaces(_query);
    final jobs = repo.searchJobs(_query);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 16,
        title: TextField(
          controller: _controller,
          textInputAction: TextInputAction.search,
          onChanged: (v) => setState(() => _query = v),
          decoration: InputDecoration(
            hintText: 'Search shops, food, services…',
            prefixIcon: const Icon(Icons.search_rounded),
            suffixIcon: _query.isEmpty
                ? null
                : IconButton(
                    tooltip: 'Clear',
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => _set('')),
            filled: true,
            border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide.none),
            contentPadding: const EdgeInsets.symmetric(vertical: 0),
          ),
        ),
      ),
      body: _query.trim().isEmpty
          ? ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text('Popular searches', style: theme.textTheme.titleMedium),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final s in _suggestions)
                      ActionChip(label: Text(s), onPressed: () => _set(s)),
                  ],
                ),
              ],
            )
          : PlaceList(
              places: places,
              emptyText: jobs.isEmpty
                  ? 'No results for “$_query”.'
                  : 'No places found, but there are matching jobs above.',
              header: jobs.isEmpty
                  ? null
                  : Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text('Jobs', style: theme.textTheme.titleMedium),
                          const SizedBox(height: 8),
                          for (final j in jobs)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: JobTile(job: j),
                            ),
                          if (places.isNotEmpty)
                            Text('Places', style: theme.textTheme.titleMedium),
                        ],
                      ),
                    ),
            ),
    );
  }
}
