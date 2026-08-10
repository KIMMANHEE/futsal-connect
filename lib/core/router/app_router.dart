import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/auth/auth_providers.dart';
import '../../features/auth/login_screen.dart';
import '../../features/auth/profile_setup_screen.dart';
import '../../features/announcement/announcement_screen.dart';
import '../../features/auth/splash_screen.dart';
import '../../features/chat/chat_screen.dart';
import '../../features/club/club_detail_screen.dart';
import '../../features/club/club_screen.dart';
import '../../features/club/scan_join_screen.dart';
import '../../features/dashboard/dashboard_screen.dart';
import '../../features/dues/dues_screen.dart';
import '../../features/gameday/draft_screen.dart';
import '../../features/gameday/game_day_detail_screen.dart';
import '../../features/gameday/game_day_screen.dart';
import '../../features/gameday/match_board_screen.dart';
import '../../features/profile/profile_screen.dart';
import '../../features/schedule/schedule_screen.dart';
import '../../features/scoring/scoring_screen.dart';
import '../../features/settlement/game_settlement_screen.dart';
import '../../features/settlement/settlement_screen.dart';
import '../../features/team/rps_screen.dart';
import '../../features/team/team_composition_screen.dart';
import '../../features/tier/tier_rating_screen.dart';
import '../../features/vote/vote_screen.dart';
import 'go_router_refresh_stream.dart';
import '../widgets/app_bottom_nav.dart';

/// 앱 라우터 provider.
///
/// FirebaseAuth 로그인 상태에 따라 접근을 제어한다.
/// - 미로그인: 로그인/회원가입 화면만 접근 가능 (그 외 경로는 /login으로)
/// - 로그인: 하단 6탭 등 앱 본화면 접근 (/splash·인증 화면이면 /main으로)
/// authStateChanges 이벤트마다 [GoRouterRefreshStream]이 redirect를 재평가한다.
///
/// 하단 6탭은 [StatefulShellRoute.indexedStack]으로 구성해 탭 상태를 유지하고,
/// 스플래시/로그인/회원가입/가위바위보는 탭 밖의 전체화면 라우트다.
final routerProvider = Provider<GoRouter>((ref) {
  final authRepaint = GoRouterRefreshStream(
    ref.watch(firebaseAuthProvider).authStateChanges(),
  );
  ref.onDispose(authRepaint.dispose);

  return GoRouter(
    initialLocation: '/splash',
    refreshListenable: authRepaint,
    redirect: (context, state) {
      final loc = state.matchedLocation;
      const authLocations = {'/login', '/profile-setup'};

      // 로그인 여부는 항상 최신인 currentUser로 판단한다.
      // (authStateChanges 스트림과 리다이렉트 트리거의 갱신 순서 레이스를 피함)
      final loggedIn = ref.read(firebaseAuthProvider).currentUser != null;

      if (!loggedIn) {
        // 미로그인: 로그인/회원가입 화면만 허용, 나머지는 로그인으로.
        return authLocations.contains(loc) ? null : '/login';
      }

      // 로그인 상태: 스플래시/로그인/회원가입에 있으면 메인으로.
      if (loc == '/splash' || authLocations.contains(loc)) {
        return '/main';
      }
      return null;
    },
    routes: [
      GoRoute(path: '/splash', builder: (_, __) => const SplashScreen()),
      GoRoute(path: '/login', builder: (_, __) => const LoginScreen()),
      GoRoute(
          path: '/profile-setup',
          builder: (_, __) => const ProfileSetupScreen()),
      GoRoute(path: '/rps', builder: (_, __) => const RpsScreen()),
      GoRoute(path: '/clubs', builder: (_, __) => const ClubScreen()),
      GoRoute(
          path: '/club-detail',
          builder: (_, __) => const ClubDetailScreen()),
      GoRoute(
          path: '/scan-join', builder: (_, __) => const ScanJoinScreen()),
      GoRoute(
          path: '/announcements',
          builder: (_, __) => const AnnouncementScreen()),
      GoRoute(
          path: '/settlements', builder: (_, __) => const SettlementScreen()),
      GoRoute(
          path: '/schedules', builder: (_, __) => const ScheduleScreen()),
      GoRoute(
          path: '/tiers', builder: (_, __) => const TierRatingScreen()),
      GoRoute(
          path: '/gamedays', builder: (_, __) => const GameDayScreen()),
      GoRoute(
          path: '/gameday/:id',
          builder: (_, state) =>
              GameDayDetailScreen(gameDayId: state.pathParameters['id']!)),
      GoRoute(
          path: '/gameday/:id/draft',
          builder: (_, state) =>
              DraftScreen(gameDayId: state.pathParameters['id']!)),
      GoRoute(
          path: '/gameday/:id/play',
          builder: (_, state) =>
              MatchBoardScreen(gameDayId: state.pathParameters['id']!)),
      GoRoute(
          path: '/gameday/:id/settle',
          builder: (_, state) =>
              GameSettlementScreen(gameDayId: state.pathParameters['id']!)),
      GoRoute(path: '/dues', builder: (_, __) => const DuesScreen()),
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
            GoRoute(
                path: '/profile', builder: (_, __) => const ProfileScreen()),
          ]),
        ],
      ),
    ],
  );
});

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
