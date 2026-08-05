import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../features/auth/login_screen.dart';
import '../../features/auth/profile_setup_screen.dart';
import '../../features/auth/splash_screen.dart';
import '../../features/chat/chat_screen.dart';
import '../../features/dashboard/dashboard_screen.dart';
import '../../features/profile/profile_screen.dart';
import '../../features/scoring/scoring_screen.dart';
import '../../features/team/rps_screen.dart';
import '../../features/team/team_composition_screen.dart';
import '../../features/vote/vote_screen.dart';
import '../widgets/app_bottom_nav.dart';

/// 앱 라우터.
///
/// 하단 6탭은 [StatefulShellRoute.indexedStack]으로 구성해 탭 전환 시
/// 각 탭의 상태(스크롤/타이머 등)를 유지한다. 스플래시/로그인/프로필설정/가위바위보는
/// 탭 밖의 전체화면 라우트다.
final appRouter = GoRouter(
  initialLocation: '/splash',
  routes: [
    GoRoute(path: '/splash', builder: (_, __) => const SplashScreen()),
    GoRoute(path: '/login', builder: (_, __) => const LoginScreen()),
    GoRoute(
        path: '/profile-setup',
        builder: (_, __) => const ProfileSetupScreen()),
    GoRoute(path: '/rps', builder: (_, __) => const RpsScreen()),
    StatefulShellRoute.indexedStack(
      builder: (_, __, navigationShell) =>
          MainShell(navigationShell: navigationShell),
      branches: [
        StatefulShellBranch(routes: [
          GoRoute(path: '/main', builder: (_, __) => const DashboardScreen()),
        ]),
        StatefulShellBranch(routes: [
          GoRoute(path: '/vote', builder: (_, __) => const VoteScreen()),
        ]),
        StatefulShellBranch(routes: [
          GoRoute(
              path: '/teams',
              builder: (_, __) => const TeamCompositionScreen()),
        ]),
        StatefulShellBranch(routes: [
          GoRoute(
              path: '/scoring', builder: (_, __) => const ScoringScreen()),
        ]),
        StatefulShellBranch(routes: [
          GoRoute(path: '/chat', builder: (_, __) => const ChatScreen()),
        ]),
        StatefulShellBranch(routes: [
          GoRoute(path: '/profile', builder: (_, __) => const ProfileScreen()),
        ]),
      ],
    ),
  ],
);

/// 하단 탭 셸: 현재 탭 화면 + [AppBottomNav].
class MainShell extends StatelessWidget {
  const MainShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: navigationShell,
      bottomNavigationBar: AppBottomNav(
        currentIndex: navigationShell.currentIndex,
        onTap: (i) => navigationShell.goBranch(
          i,
          initialLocation: i == navigationShell.currentIndex,
        ),
      ),
    );
  }
}
