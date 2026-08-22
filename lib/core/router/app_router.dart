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
import '../../features/gameday/teams_tab_screen.dart';
import '../../features/profile/profile_edit_screen.dart';
import '../../features/profile/profile_screen.dart';
import '../../features/gameday/score_tab_screen.dart';
import '../../features/settlement/game_settlement_screen.dart';
import '../../features/team/rps_screen.dart';
import '../../features/tier/tier_rating_screen.dart';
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

  // 프로필 문서 상태(없음↔있음)와 인증 컨트롤러 로딩이 바뀌면 게이트를
  // 다시 평가해야 하므로, 두 provider 변화 때 라우터를 새로고침한다.
  ref.listen(currentUserProfileProvider, (_, __) => authRepaint.poke());
  ref.listen(authControllerProvider, (_, __) => authRepaint.poke());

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

      // 로그인/회원가입/소셜 처리가 진행 중이거나 프로필을 아직 못 읽었으면
      // 스플래시에서 대기한다(중간에 엉뚱한 화면이 깜빡이는 것을 방지).
      final authBusy = ref.read(authControllerProvider).isLoading;
      final profileAsync = ref.read(currentUserProfileProvider);
      final profileResolving = profileAsync.isLoading && !profileAsync.hasValue;
      if (authBusy || profileResolving) {
        return loc == '/splash' ? null : '/splash';
      }

      // 로그인했지만 프로필 문서가 없으면(소셜 최초 로그인) 필수 입력 화면으로.
      final hasProfile = profileAsync.valueOrNull != null;
      if (!hasProfile) {
        return loc == '/profile-complete' ? null : '/profile-complete';
      }

      // 프로필이 있으면 대기/인증/완성 화면에 있을 때 메인으로 보낸다.
      if (loc == '/splash' ||
          loc == '/profile-complete' ||
          authLocations.contains(loc)) {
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
      // 소셜 최초 로그인 시 필수 프로필 입력(게이트가 이 경로로 강제한다).
      GoRoute(
          path: '/profile-complete',
          builder: (_, __) =>
              const ProfileEditScreen(mode: ProfileFormMode.complete)),
      // 프로필 수정(프로필 탭의 '프로필 수정' 버튼에서 진입).
      GoRoute(
          path: '/profile-edit',
          builder: (_, __) =>
              const ProfileEditScreen(mode: ProfileFormMode.edit)),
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
            GoRoute(path: '/vote', builder: (_, __) => const GameDayScreen()),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(
                path: '/teams',
                builder: (_, __) => const TeamsTabScreen()),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(
                path: '/scoring', builder: (_, __) => const ScoreTabScreen()),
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
