import 'package:material_ui/material_ui.dart';

import '../theme/folio_theme.dart';
import 'discover_screen.dart';
import 'journal_screen.dart';
import 'library_screen.dart';
import 'social_screen.dart';
import 'stats_screen.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 0;

  static const _screens = [
    LibraryScreen(),
    DiscoverScreen(),
    JournalScreen(),
    StatsScreen(),
    SocialScreen(),
  ];

  static const _destinations = [
    (label: 'Library', icon: Icons.auto_stories_outlined, selected: Icons.auto_stories_rounded),
    (label: 'Discover', icon: Icons.explore_outlined, selected: Icons.explore_rounded),
    (label: 'Journal', icon: Icons.format_quote_outlined, selected: Icons.format_quote_rounded),
    (label: 'Stats', icon: Icons.bar_chart_outlined, selected: Icons.bar_chart_rounded),
    (label: 'Social', icon: Icons.groups_outlined, selected: Icons.groups_rounded),
  ];

  @override
  Widget build(BuildContext context) {
    final c = context.folio;
    final isWide = MediaQuery.sizeOf(context).width >= 760;

    if (isWide) {
      return Scaffold(
        body: Row(
          children: [
            NavigationRail(
              selectedIndex: _index,
              labelType: NavigationRailLabelType.all,
              minWidth: 76,
              onDestinationSelected: (i) => setState(() => _index = i),
              leading: const Padding(
                padding: EdgeInsets.only(top: 12, bottom: 20),
                child: BookmarkTick(width: 3, height: 24),
              ),
              destinations: _destinations
                  .map(
                    (d) => NavigationRailDestination(
                      icon: Icon(d.icon),
                      selectedIcon: Icon(d.selected),
                      label: Text(d.label),
                    ),
                  )
                  .toList(),
            ),
            VerticalDivider(width: 1, thickness: 1, color: c.divider),
            Expanded(
              child: IndexedStack(index: _index, children: _screens),
            ),
          ],
        ),
      );
    }

    return Scaffold(
      body: IndexedStack(index: _index, children: _screens),
      bottomNavigationBar: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: c.divider, width: 1)),
        ),
        child: NavigationBar(
          selectedIndex: _index,
          onDestinationSelected: (i) => setState(() => _index = i),
          destinations: _destinations
              .map(
                (d) => NavigationDestination(
                  icon: Icon(d.icon),
                  selectedIcon: Icon(d.selected),
                  label: d.label,
                ),
              )
              .toList(),
        ),
      ),
    );
  }
}
