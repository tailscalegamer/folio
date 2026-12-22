import 'package:material_ui/material_ui.dart';

import 'screens/home_shell.dart';
import 'screens/onboarding_screen.dart';
import 'state/folio_store.dart';
import 'theme/folio_theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final store = FolioStore();
  store.loadFromPrefs();
  runApp(FolioApp(store: store));
}

class FolioApp extends StatelessWidget {
  const FolioApp({super.key, required this.store});

  final FolioStore store;

  @override
  Widget build(BuildContext context) {
    return FolioScope(
      store: store,
      child: ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          return MaterialApp(
            title: 'Folio — Book Reader & Tracker',
            debugShowCheckedModeBanner: false,
            theme: FolioTheme.light(),
            darkTheme: FolioTheme.dark(),
            themeMode: store.darkMode ? ThemeMode.dark : ThemeMode.light,
            home: store.profile.onboardingCompleted
                ? const HomeShell()
                : const OnboardingScreen(),
          );
        },
      ),
    );
  }
}
