import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:google_fonts/google_fonts.dart';

import 'app_theme.dart';
import 'providers/journal_provider.dart';
import 'providers/coping_provider.dart';
import 'providers/suggestion_provider.dart';
import 'providers/notification_provider.dart';
import 'providers/auth_provider.dart';
import 'screens/home_screen.dart';
import 'screens/login_screen.dart';
import 'screens/history_screen.dart';
import 'screens/analytics_screen.dart';
import 'screens/coping_screen.dart';
import 'screens/settings_screen.dart';
import 'screens/notifications_screen.dart';
import 'services/notification_service.dart';

void main() async {
  try {
    WidgetsFlutterBinding.ensureInitialized();
    debugPrint('🚀 Uygulama başlatılıyor...');
    
    await NotificationService().init();
    await NotificationService().requestPermission();
    debugPrint('🔔 Bildirim servisi ve izinler hazır.');
    
    runApp(const MoodJournalApp());
  } catch (e, stack) {
    debugPrint('❌ KRİTİK BAŞLATMA HATASI: $e');
    debugPrint('📄 STACK TRACE: $stack');
  }
}

class MoodJournalApp extends StatefulWidget {
  const MoodJournalApp({super.key});

  static final ValueNotifier<ThemeMode> themeNotifier =
      ValueNotifier(ThemeMode.system);

  @override
  State<MoodJournalApp> createState() => _MoodJournalAppState();
}

class _MoodJournalAppState extends State<MoodJournalApp> {
  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => JournalProvider()..loadEntries()),
        ChangeNotifierProvider(create: (_) => CopingProvider()..loadStrategies()),
        ChangeNotifierProvider(create: (_) => SuggestionProvider()..initialize()),
        ChangeNotifierProvider(create: (_) => NotificationProvider()..loadNotifications()),
        ChangeNotifierProvider(create: (_) => AuthProvider()..checkAuthStatus()),
      ],
      child: ValueListenableBuilder<ThemeMode>(
        valueListenable: MoodJournalApp.themeNotifier,
        builder: (context, themeMode, _) {
          return MaterialApp(
            title: 'MoodJournal',
            debugShowCheckedModeBanner: false,
            theme: AppTheme.lightTheme,
            darkTheme: AppTheme.darkTheme,
            themeMode: themeMode,
            home: Consumer<AuthProvider>(
              builder: (context, auth, _) {
                if (auth.isLoading) {
                  return const Scaffold(
                    body: Center(child: CircularProgressIndicator()),
                  );
                }
                return auth.isAuthenticated ? const MainNavigation() : const LoginScreen();
              },
            ),
          );
        },
      ),
    );
  }
}

class MainNavigation extends StatefulWidget {
  const MainNavigation({super.key});

  @override
  State<MainNavigation> createState() => _MainNavigationState();
}

class _MainNavigationState extends State<MainNavigation>
    with TickerProviderStateMixin {
  int _currentIndex = 0;
  late List<Widget> _screens;
  late AnimationController _fabAnimController;

  @override
  void initState() {
    super.initState();
    _screens = [
      const HomeScreen(),
      const NotificationsScreen(),
      const HistoryScreen(),
      const AnalyticsScreen(),
      const CopingScreen(),
      const SettingsScreen(),
    ];
    _fabAnimController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    )..forward();
  }

  @override
  void dispose() {
    _fabAnimController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      body: AnimatedSwitcher(
        duration: const Duration(milliseconds: 300),
        transitionBuilder: (child, animation) {
          return FadeTransition(opacity: animation, child: child);
        },
        child: _screens[_currentIndex],
      ),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          boxShadow: [
            BoxShadow(
              color: isDark
                  ? Colors.black.withOpacity(0.3)
                  : Colors.grey.withOpacity(0.15),
              blurRadius: 20,
              offset: const Offset(0, -5),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
          child: BottomNavigationBar(
            currentIndex: _currentIndex,
            onTap: (index) => setState(() => _currentIndex = index),
            type: BottomNavigationBarType.fixed,
            backgroundColor: isDark
                ? AppTheme.darkSurface
                : Colors.white,
            selectedItemColor: AppTheme.primaryColor,
            unselectedItemColor: isDark
                ? Colors.grey[500]
                : Colors.grey[400],
            selectedLabelStyle: GoogleFonts.poppins(
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
            unselectedLabelStyle: GoogleFonts.poppins(fontSize: 11),
            elevation: 0,
            items: [
              const BottomNavigationBarItem(
                icon: Icon(Icons.home_rounded),
                label: 'Ana Sayfa',
              ),
              BottomNavigationBarItem(
                icon: Consumer<NotificationProvider>(
                  builder: (context, nProvider, _) {
                    return Badge(
                      label: Text(nProvider.unreadCount.toString()),
                      isLabelVisible: nProvider.unreadCount > 0,
                      child: const Icon(Icons.notifications_rounded),
                    );
                  },
                ),
                label: 'Bildirimler',
              ),
              const BottomNavigationBarItem(
                icon: Icon(Icons.history_rounded),
                label: 'Geçmiş',
              ),
              const BottomNavigationBarItem(
                icon: Icon(Icons.bar_chart_rounded),
                label: 'İstatistik',
              ),
              const BottomNavigationBarItem(
                icon: Icon(Icons.spa_rounded),
                label: 'Stratejiler',
              ),
              const BottomNavigationBarItem(
                icon: Icon(Icons.settings_rounded),
                label: 'Ayarlar',
              ),
            ],
          ),
        ),
      ),
    );
  }
}
