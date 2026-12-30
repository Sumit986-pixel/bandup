import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../features/home/presentation/widgets/home_nav_bar.dart';

/// Home / Practice / Progress / Learn with the bottom bar. Each tab keeps
/// its own state (StatefulShellRoute.indexedStack).
class MainShell extends StatelessWidget {
  const MainShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: navigationShell,
      bottomNavigationBar: HomeNavBar(
        selected: navigationShell.currentIndex,
        // Tapping the current tab again returns it to its first screen.
        onTap: (i) => navigationShell.goBranch(
          i,
          initialLocation: i == navigationShell.currentIndex,
        ),
      ),
    );
  }
}
