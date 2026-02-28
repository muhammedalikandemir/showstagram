// ============================================================
// Güncelleyen: Bilal
// Theme Provider & AuthGate Entegrasyonu
// ============================================================

import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';
import 'providers/theme_provider.dart';
import 'providers/terms_provider.dart';
import 'providers/language_provider.dart';
import 'core/theme/app_theme.dart';
import 'core/auth/auth_gate.dart';
import 'core/navigation/app_route_observer.dart';
import 'screens/terms/terms_of_service_screen.dart';
import 'features/activity/presentation/pages/activity_page.dart';
import 'features/feed/presentation/pages/home_page.dart';
import 'features/profile/presentation/pages/profile_page.dart';
import 'features/reels/presentation/pages/reels_page.dart';
import 'features/search/presentation/pages/search_page.dart';
import 'services/database_service.dart';
import 'services/notification_service.dart';
import 'shared/widgets/bottom_nav_bar.dart';

final GlobalKey<NavigatorState> appNavigatorKey = GlobalKey<NavigatorState>();

class App extends StatelessWidget {
  const App({super.key});

  @override
  Widget build(BuildContext context) {
    NotificationService.instance.attachNavigatorKey(appNavigatorKey);
    return Consumer2<ThemeProvider, LanguageProvider>(
      builder: (context, themeProvider, languageProvider, _) {
        return MaterialApp(
          debugShowCheckedModeBanner: false,
          navigatorKey: appNavigatorKey,
          navigatorObservers: [appRouteObserver],
          theme: AppTheme.light,
          darkTheme: AppTheme.dark,
          themeMode: themeProvider.themeMode,
          locale: languageProvider.locale,
          supportedLocales: const [
            Locale('tr'),
            Locale('en'),
          ],
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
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
  const MainShell({
    super.key,
    this.initialIndex = 0,
  });

  final int initialIndex;

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> with WidgetsBindingObserver {
  late int _currentIndex;
  int _activityUnreadCount = 0;

  final _db = DatabaseService();
  StreamSubscription<int>? _activityCountSub;

  List<Widget> _buildPages() {
    return [
      const HomePage(),
      const SearchPage(),
      ReelsPage(isTabActive: _currentIndex == 2),
      const ActivityPage(),
      const ProfilePage(),
    ];
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _currentIndex = widget.initialIndex.clamp(0, 4);
    _subscribeActivityCount();
    _setPresence(true);
  }

  Future<void> _setPresence(bool online) async {
    final uid = FirebaseAuth.instance.currentUser?.uid ?? '';
    if (uid.isEmpty) return;
    await _db.setUserPresence(userId: uid, isOnline: online);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _setPresence(true);
      return;
    }
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached ||
        state == AppLifecycleState.hidden) {
      _setPresence(false);
    }
  }

  void _subscribeActivityCount() {
    final uid = FirebaseAuth.instance.currentUser?.uid ?? '';
    if (uid.isEmpty) return;
    _activityCountSub = _db.getUnreadNotificationCount(uid).listen((count) {
      if (mounted) setState(() => _activityUnreadCount = count);
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _setPresence(false);
    _activityCountSub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pages = _buildPages();
    return PopScope(
      canPop: _currentIndex == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (_currentIndex != 0 && mounted) {
          setState(() {
            _currentIndex = 0;
          });
        }
      },
      child: Scaffold(
        body: TweenAnimationBuilder<double>(
          key: ValueKey<int>(_currentIndex),
          tween: Tween<double>(begin: 0.985, end: 1.0),
          duration: const Duration(milliseconds: 170),
          curve: Curves.easeOutCubic,
          builder: (context, value, child) {
            return Opacity(
              opacity: value.clamp(0.92, 1.0),
              child: Transform.scale(scale: value, child: child),
            );
          },
          child: IndexedStack(
            index: _currentIndex,
            children: pages,
          ),
        ),
        bottomNavigationBar: AppBottomNavBar(
          currentIndex: _currentIndex,
          activityUnreadCount: _activityUnreadCount,
          onTap: (index) => setState(() {
            _currentIndex = index;
          }),
        ),
      ),
    );
  }
}
