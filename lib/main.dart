import 'package:material_ui/material_ui.dart';

import 'screens/home_shell.dart';
import 'screens/onboarding_screen.dart';
import 'state/folio_store.dart';
import 'theme/folio_theme.dart';
import 'widgets/awraqio_splash_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final store = FolioStore();
  store.loadFromPrefs();
  runApp(FolioApp(store: store));
}

class FolioApp extends StatefulWidget {
  const FolioApp({
    super.key,
    required this.store,
    this.showSplash = true,
  });

  final FolioStore store;
  final bool showSplash;

  @override
  State<FolioApp> createState() => _FolioAppState();
}

class _FolioAppState extends State<FolioApp> {
  late bool _showingSplash;

  @override
  void initState() {
    super.initState();
    _showingSplash = widget.showSplash;
  }

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    return FolioScope(
      store: store,
      child: ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          return MaterialApp(
            title: 'Awraqio',
            debugShowCheckedModeBanner: false,
            theme: FolioTheme.light(),
            darkTheme: FolioTheme.dark(),
            themeMode: store.darkMode ? ThemeMode.dark : ThemeMode.light,
            home: AnimatedSwitcher(
              duration: FolioMotion.duration(
                context,
                const Duration(milliseconds: AwraqioSplashTiming.exitFadeMs),
              ),
              switchInCurve: FolioMotion.curve,
              switchOutCurve: FolioMotion.curve,
              child: _showingSplash
                  ? AwraqioSplashScreen(
                      key: const ValueKey('awraqio_splash'),
                      onComplete: () {
                        if (mounted) {
                          setState(() => _showingSplash = false);
                        }
                      },
                    )
                  : KeyedSubtree(
                      key: ValueKey(
                        store.profile.onboardingCompleted
                            ? 'awraqio_home'
                            : 'awraqio_onboarding',
                      ),
                      child: store.profile.onboardingCompleted
                          ? const HomeShell()
                          : const OnboardingScreen(),
                    ),
            ),
          );
        },
      ),
    );
  }
}
