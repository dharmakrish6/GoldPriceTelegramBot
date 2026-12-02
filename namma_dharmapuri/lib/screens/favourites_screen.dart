import 'package:material_ui/material_ui.dart';

import '../widgets.dart';

class FavouritesScreen extends StatelessWidget {
  const FavouritesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final repo = RepoScope.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Saved places')),
      body: PlaceList(
        places: repo.favouritePlaces(),
        emptyText:
            'Tap the bookmark icon on any place to save it here.\nSaved places are stored only on this phone.',
      ),
    );
  }
}
