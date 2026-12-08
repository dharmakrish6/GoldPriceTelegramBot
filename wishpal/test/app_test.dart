import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wishpal/core/models.dart';
import 'package:wishpal/data/store.dart';
import 'package:wishpal/main.dart';
import 'package:wishpal/screens/import_screen.dart';
import 'package:provider/provider.dart';
import 'package:wishpal/services/importers.dart';

Future<AppStore> sampleStore() async {
  SharedPreferences.setMockInitialValues({});
  final store = await AppStore.load();
  final now = DateTime.now();
  final asha = Person(name: 'Asha Iyer', phone: '9876543210', relation: 'Family', notes: 'Loves dark chocolate');
  final ravi = Person(name: 'Ravi Kumar', relation: 'Friend');
  store.persons.addAll([asha, ravi]);
  store.occasions.addAll([
    Occasion(personId: asha.id, type: OccasionType.birthday, month: now.month, day: now.day, year: now.year - 30),
    Occasion(personId: ravi.id, type: OccasionType.anniversary, month: now.add(const Duration(days: 3)).month, day: now.add(const Duration(days: 3)).day, year: now.year - 10),
  ]);
  await store.save();
  return store;
}

void main() {
  testWidgets('home shows today and upcoming, send sheet opens with suggestion', (tester) async {
    final store = await sampleStore();
    await tester.pumpWidget(WishPalApp(store: store));
    await tester.pumpAndSettle();

    expect(find.text("Asha Iyer's Birthday"), findsOneWidget);
    expect(find.text("Ravi Kumar's Anniversary"), findsOneWidget);
    expect(find.textContaining('Turning 30'), findsOneWidget);
    expect(find.textContaining('Tin anniversary'), findsOneWidget);

    await tester.tap(find.byTooltip('Wish on WhatsApp').first);
    await tester.pumpAndSettle();
    expect(find.textContaining('Send to Asha on WhatsApp'), findsOneWidget);
    expect(find.textContaining('Loves dark chocolate'), findsOneWidget);
    final field = tester.widget<TextField>(find.widgetWithText(TextField, 'Message'));
    expect(field.controller!.text, contains('Asha'));
  });

  testWidgets('all tabs render', (tester) async {
    final store = await sampleStore();
    await tester.pumpWidget(WishPalApp(store: store));
    await tester.pumpAndSettle();
    for (final tab in ['Calendar', 'People', 'More']) {
      await tester.tap(find.text(tab));
      await tester.pumpAndSettle();
    }
    expect(find.text('Festival greetings'), findsOneWidget);
    await tester.tap(find.text('People'));
    await tester.pumpAndSettle();
    expect(find.text('Asha Iyer'), findsOneWidget);

    // Opening a page while several tabs (each with a FAB) are alive must not
    // cause a Hero tag clash.
    await tester.tap(find.text('Asha Iyer'));
    await tester.pumpAndSettle();
    expect(find.text('Gift ideas & notes'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('import commit links people, de-duplicates and keeps phone numbers', () async {
    final store = await sampleStore();
    final items = Importers.parseFileText(
      'BEGIN:VCARD\nFN:Meena S\nTEL;TYPE=CELL:+91 90000 11111\nBDAY:--0704\nEND:VCARD\n'
      'BEGIN:VCARD\nFN:Asha Iyer\nTEL:1234\nEND:VCARD\n',
    );
    for (final i in items) {
      i.selected = true;
    }
    final (people, added) = await Importers.commit(store, items);
    expect(people, 1);
    expect(added, 1);
    expect(store.findPersonByName('Meena S')!.phone, '+91 90000 11111');
    expect(store.findPersonByName('Asha Iyer')!.phone, '9876543210'); // not overwritten
    final again = await Importers.commit(store, Importers.parseFileText(
      'BEGIN:VCARD\nFN:Meena S\nBDAY:--0704\nEND:VCARD\n',
    ));
    expect(again, (0, 0));
  });

  test('wish log marks occasion as wished and backup round-trips', () async {
    final store = await sampleStore();
    final o = store.occasions.first;
    expect(store.wishedFor(o, DateTime.now()), isFalse);
    await store.logWish(occasion: o, label: 'test', message: 'hi');
    expect(store.wishedFor(o, DateTime.now()), isTrue);

    final json = store.exportBackup();
    await store.clearAll();
    expect(store.persons, isEmpty);
    await store.restoreBackup(json);
    expect(store.persons, hasLength(2));
    expect(store.wishes, hasLength(1));
  });

  testWidgets('contacts import shows a disclosure first; declining asks for nothing', (tester) async {
    final store = await sampleStore();
    await tester.pumpWidget(ChangeNotifierProvider.value(
      value: store,
      child: const MaterialApp(home: ImportScreen()),
    ));
    await tester.tap(find.text('Phone contacts'));
    await tester.pumpAndSettle();
    expect(find.text('Allow access to your contacts?'), findsOneWidget);
    expect(find.textContaining('never uploaded, shared or sold'), findsOneWidget);
    await tester.tap(find.text('Not now'));
    await tester.pumpAndSettle();
    expect(find.text('Allow access to your contacts?'), findsNothing);
  });

  testWidgets('privacy policy is reachable from More', (tester) async {
    final store = await sampleStore();
    await tester.pumpWidget(WishPalApp(store: store));
    await tester.pumpAndSettle();
    await tester.tap(find.text('More'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Privacy policy'), 300, scrollable: find.byType(Scrollable).last);
    await tester.tap(find.text('Privacy policy'));
    await tester.pumpAndSettle();
    expect(find.text('WishPal Privacy Policy'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Contacts permission'), 300, scrollable: find.byType(Scrollable).last);
    expect(find.text('Contacts permission'), findsOneWidget);
  });
}
