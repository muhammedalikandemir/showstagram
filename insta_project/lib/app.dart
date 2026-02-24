// ============================================================
// Güncelleyen: Bilal
// Theme Provider & AuthGate Entegrasyonu
// ============================================================

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'providers/theme_provider.dart';
import 'providers/terms_provider.dart';
import 'core/theme/app_theme.dart';
import 'core/auth/auth_gate.dart';
import 'screens/terms/terms_of_service_screen.dart';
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
    return Consumer<ThemeProvider>(
      builder: (context, themeProvider, _) {
        return MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light,
          darkTheme: AppTheme.dark,
          themeMode: themeProvider.themeMode,
          home: const _TermsGate(),
        );
      },
    );
  }
}

/// Kullanım şartları kabul durumuna göre yönlendiren gate widget.
/// - TermsProvider henüz yüklenmediğinde yükleniyor ekranı gösterir.
/// - Kabul edilmediyse TermsOfServiceScreen gösterir.
/// - Kabul edildiyse AuthGate'ı gösterir.
class _TermsGate extends StatelessWidget {
  const _TermsGate();

  @override
  Widget build(BuildContext context) {
    return Consumer<TermsProvider>(
      builder: (context, terms, _) {
        // SharedPreferences henüz okunmadı
        if (!terms.initialized) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        // Şartlar kabul edilmemiş → Şartlar ekranı
        if (!terms.accepted) {
          return const TermsOfServiceScreen();
        }
        // Şartlar kabul edildi → normal auth akışı
        return const AuthGate();
      },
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
  void initState() {
    super.initState();
  }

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
