import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../features/activity/screens/activity_screen.dart';
import '../../features/auth/providers/auth_provider.dart';
import '../../features/auth/screens/forgot_password_screen.dart';
import '../../features/auth/screens/sign_in_screen.dart';
import '../../features/auth/screens/sign_up_screen.dart';
import '../../features/auth/screens/welcome_screen.dart';
import '../../features/brand/screens/brand_detail_screen.dart';
import '../../features/home/screens/home_screen.dart';
import '../../features/lists/screens/list_detail_screen.dart';
import '../../features/perfume_detail/screens/perfume_detail_screen.dart';
import '../../features/profile/screens/edit_profile_screen.dart';
import '../../features/profile/screens/profile_screen.dart';
import '../../features/review/screens/write_review_screen.dart';
import '../../features/search/screens/search_screen.dart';
import '../constants/app_colors.dart';

// Shell route key — keeps bottom nav persistent
final _shellKey = GlobalKey<NavigatorState>();

// Reactive notifier for GoRouter refresh on auth change
class _AuthChangeNotifier extends ChangeNotifier {
  void notify() => notifyListeners();
}

final _authNotifierProvider = Provider<_AuthChangeNotifier>((ref) {
  final notifier = _AuthChangeNotifier();
  ref.listen(authStateProvider, (_, __) => notifier.notify());
  ref.onDispose(notifier.dispose);
  return notifier;
});

final routerProvider = Provider<GoRouter>((ref) {
  final authListenable = ref.watch(_authNotifierProvider);

  return GoRouter(
    initialLocation: '/',
    refreshListenable: authListenable,
    redirect: (context, state) {
      final isAuth = ref.read(isAuthenticatedProvider);
      final loc = state.matchedLocation;
      final isAuthRoute = loc == '/welcome' ||
          loc == '/sign-in' ||
          loc == '/sign-up' ||
          loc == '/forgot-password';

      if (!isAuth && !isAuthRoute) return '/welcome';
      if (isAuth && isAuthRoute) return '/';
      return null;
    },
    routes: [
      // ─── Main Shell (bottom nav) ──────────────────────────────────
      ShellRoute(
        navigatorKey: _shellKey,
        builder: (context, state, child) => _MainShell(child: child),
        routes: [
          GoRoute(path: '/profile', builder: (_, __) => const ProfileScreen()),
          GoRoute(path: '/', builder: (_, __) => const HomeScreen()),
          GoRoute(path: '/activity', builder: (_, __) => const ActivityScreen()),
          GoRoute(path: '/search', builder: (_, __) => const SearchScreen()),
        ],
      ),

      // ─── Auth routes ──────────────────────────────────────────────
      GoRoute(path: '/welcome', builder: (_, __) => const WelcomeScreen()),
      GoRoute(path: '/sign-in', builder: (_, __) => const SignInScreen()),
      GoRoute(path: '/sign-up', builder: (_, __) => const SignUpScreen()),
      GoRoute(
        path: '/forgot-password',
        builder: (_, __) => const ForgotPasswordScreen(),
      ),

      // ─── Content routes (no bottom nav) ──────────────────────────
      GoRoute(
        path: '/perfume/:slug',
        builder: (_, state) =>
            PerfumeDetailScreen(slug: state.pathParameters['slug']!),
      ),
      GoRoute(
        path: '/perfume/:slug/write-review',
        builder: (_, state) =>
            WriteReviewScreen(slug: state.pathParameters['slug']!),
      ),
      GoRoute(
        path: '/brand/:slug',
        builder: (_, state) =>
            BrandDetailScreen(slug: state.pathParameters['slug']!),
      ),
      GoRoute(
        path: '/profile/edit',
        builder: (_, __) => const EditProfileScreen(),
      ),
      GoRoute(
        path: '/profile/:username',
        builder: (_, state) =>
            ProfileScreen(username: state.pathParameters['username']),
      ),
      GoRoute(
        path: '/list/:slug',
        builder: (_, state) =>
            ListDetailScreen(slug: state.pathParameters['slug']!),
      ),
    ],
  );
});

// ─── Main Shell with Bottom Navigation ────────────────────────────────────────

class _MainShell extends ConsumerStatefulWidget {
  final Widget child;
  const _MainShell({required this.child});

  @override
  ConsumerState<_MainShell> createState() => _MainShellState();
}

class _MainShellState extends ConsumerState<_MainShell> {
  int _selectedIndex = 0;

  // Tab order: Profile | Keşfet | [Log center] | Haberler | Arama
  static const _tabs = ['/profile', '/', '/log', '/activity', '/search'];

  void _onTabTap(BuildContext context, int index) {
    if (index == 2) {
      // Center log button
      final isAuth = ref.read(isAuthenticatedProvider);
      if (!isAuth) {
        context.push('/sign-in');
      } else {
        context.push('/search'); // search → user picks perfume to log
      }
      return;
    }
    setState(() => _selectedIndex = index > 2 ? index - 1 : index);
    GoRouter.of(context).go(_tabs[index]);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: widget.child,
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _selectedIndex,
        onTap: (i) => _onTabTap(context, i),
        items: [
          const BottomNavigationBarItem(
            icon: Icon(Icons.person_outlined),
            activeIcon: Icon(Icons.person_rounded),
            label: 'Profil',
          ),
          const BottomNavigationBarItem(
            icon: Icon(Icons.explore_outlined),
            activeIcon: Icon(Icons.explore_rounded),
            label: 'Keşfet',
          ),
          BottomNavigationBarItem(
            icon: Container(
              width: 44,
              height: 44,
              decoration: const BoxDecoration(
                color: AppColors.secondary,
                shape: BoxShape.circle,
              ),
              child:
                  const Icon(Icons.add_rounded, color: Colors.white, size: 28),
            ),
            label: 'Yorum',
          ),
          const BottomNavigationBarItem(
            icon: Icon(Icons.newspaper_outlined),
            activeIcon: Icon(Icons.newspaper_rounded),
            label: 'Haberler',
          ),
          const BottomNavigationBarItem(
            icon: Icon(Icons.search_outlined),
            activeIcon: Icon(Icons.search_rounded),
            label: 'Arama',
          ),
        ],
      ),
    );
  }
}

