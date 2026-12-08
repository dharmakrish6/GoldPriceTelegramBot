import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'data/store.dart';
import 'screens/calendar_screen.dart';
import 'screens/contacts_screen.dart';
import 'screens/home_screen.dart';
import 'screens/more_screen.dart';
import 'screens/send_wish_sheet.dart';
import 'services/notifications.dart';

final navigatorKey = GlobalKey<NavigatorState>();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final store = await AppStore.load();
  await NotificationService.init();
  store.onDataChanged = NotificationService.reschedule;
  NotificationService.onTap = (payload) => _handlePayload(store, payload);
  runApp(WishPalApp(store: store));
  // Refresh the schedule on every launch (also rolls the window forward).
  NotificationService.reschedule(store);
}

void _handlePayload(AppStore store, String payload) {
  final ctx = navigatorKey.currentContext;
  if (ctx == null || !payload.startsWith('occ:')) return;
  final o = store.occasionById(payload.substring(4));
  if (o != null) showSendWishSheet(ctx, occasion: o, on: DateTime.now());
}

class WishPalApp extends StatelessWidget {
  final AppStore store;
  const WishPalApp({super.key, required this.store});

  ThemeData _theme(Brightness b) => ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF7C4DFF), brightness: b),
        useMaterial3: true,
        inputDecorationTheme: const InputDecorationTheme(isDense: true),
      );

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider.value(
      value: store,
      child: Consumer<AppStore>(
        builder: (_, s, _) => MaterialApp(
          title: 'WishPal',
          navigatorKey: navigatorKey,
          debugShowCheckedModeBanner: false,
          theme: _theme(Brightness.light),
          darkTheme: _theme(Brightness.dark),
          themeMode: switch (s.settings.themeMode) {
            'light' => ThemeMode.light,
            'dark' => ThemeMode.dark,
            _ => ThemeMode.system,
          },
          home: const HomeShell(),
        ),
      ),
    );
  }
}

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});
  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int tab = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final store = context.read<AppStore>();
      final launch = NotificationService.launchPayload;
      if (launch != null) {
        NotificationService.launchPayload = null;
        _handlePayload(store, launch);
      }
      // Ask for notification permission once there is something to remind about.
      if (store.settings.notificationsOn && store.occasions.isNotEmpty) {
        await NotificationService.requestPermission();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final todayCount = store.occasions.isEmpty
        ? 0
        : store.occasions.where((o) {
            final n = DateTime.now();
            return o.month == n.month && o.day == n.day && (o.recurring || o.year == n.year);
          }).length;

    return Scaffold(
      body: IndexedStack(index: tab, children: const [
        HomeScreen(),
        CalendarScreen(),
        ContactsScreen(),
        MoreScreen(),
      ]),
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab,
        onDestinationSelected: (i) => setState(() => tab = i),
        destinations: [
          NavigationDestination(
            icon: Badge(isLabelVisible: todayCount > 0, label: Text('$todayCount'), child: const Icon(Icons.home_outlined)),
            selectedIcon: const Icon(Icons.home),
            label: 'Today',
          ),
          const NavigationDestination(icon: Icon(Icons.calendar_month_outlined), selectedIcon: Icon(Icons.calendar_month), label: 'Calendar'),
          const NavigationDestination(icon: Icon(Icons.people_outline), selectedIcon: Icon(Icons.people), label: 'People'),
          const NavigationDestination(icon: Icon(Icons.more_horiz), label: 'More'),
        ],
      ),
    );
  }
}

