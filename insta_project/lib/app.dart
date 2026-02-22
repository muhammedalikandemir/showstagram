import 'package:flutter/material.dart';

import 'core/theme/app_theme.dart';
// import 'core/auth/auth_gate.dart'; // Authentication geçici olarak devre dışı
import 'features/activity/presentation/pages/activity_page.dart';
import 'features/feed/presentation/pages/home_page.dart';
import 'features/profile/presentation/pages/profile_page.dart';
import 'features/reels/presentation/pages/reels_page.dart';
import 'features/search/presentation/pages/search_page.dart';
import 'shared/widgets/bottom_nav_bar.dart';

class App extends StatelessWidget {
  const App({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      // home: const AuthGate(), // Auth geçici kapalı
      home: const MainShell(), // Direkt ana ekrana gidiyor
    );
  }
}

class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _currentIndex = 0;
  int _previousIndex = 0;

  final List<Widget> _pages = const [
    HomePage(),
    SearchPage(),
    ReelsPage(),
    ActivityPage(),
    ProfilePage(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: AnimatedSwitcher(
        duration: const Duration(milliseconds: 260),
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeInCubic,
        transitionBuilder: (child, animation) {
          final beginOffset = _currentIndex >= _previousIndex
              ? const Offset(0.04, 0)
              : const Offset(-0.04, 0);
          return FadeTransition(
            opacity: animation,
            child: SlideTransition(
              position: Tween<Offset>(
                begin: beginOffset,
                end: Offset.zero,
              ).animate(animation),
              child: child,
            ),
          );
        },
        child: KeyedSubtree(
          key: ValueKey(_currentIndex),
          child: _pages[_currentIndex],
        ),
      ),
      bottomNavigationBar: AppBottomNavBar(
        currentIndex: _currentIndex,
        onTap: (index) => setState(() {
          _previousIndex = _currentIndex;
          _currentIndex = index;
        }),
      ),
    );
  }
}
