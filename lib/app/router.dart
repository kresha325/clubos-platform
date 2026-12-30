import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:go_router/go_router.dart';

import '../features/welcome/presentation/landing_screen.dart';
import '../features/welcome/presentation/onboarding_screen.dart';
import '../features/auth/presentation/forgot_password_screen.dart';
import '../features/auth/presentation/register_screen.dart';
import '../features/auth/presentation/sign_in_screen.dart';
import '../features/auth/presentation/verify_email_screen.dart';
import '../features/dashboard/presentation/dashboard_screen.dart';
import '../features/clubs/presentation/create_club_screen.dart';
import '../features/clubs/presentation/club_workspace_screen.dart';
import '../features/clubs/presentation/invite_member_screen.dart';
import '../features/clubs/presentation/accept_invitation_screen.dart';
import '../features/clubs/presentation/member_management_screen.dart';
import '../features/clubs/presentation/website_builder_screen.dart';
import '../features/clubs/presentation/public_club_site_screen.dart';
import '../features/clubs/presentation/team_management_screen.dart';
import '../features/clubs/presentation/player_management_screen.dart';
import '../features/clubs/presentation/training_schedule_screen.dart';
import '../features/clubs/presentation/training_attendance_screen.dart';
import '../features/clubs/presentation/coach_profiles_screen.dart';
import '../features/clubs/presentation/match_management_screen.dart';
import '../features/clubs/presentation/player_performance_screen.dart';
import '../features/clubs/presentation/season_management_screen.dart';
import '../features/clubs/presentation/multi_club_league_screen.dart';

class _AuthRefresh extends ChangeNotifier {
  _AuthRefresh() {
    FirebaseAuth.instance.authStateChanges().listen((_) => notifyListeners());
    FirebaseAuth.instance.idTokenChanges().listen((_) => notifyListeners());
  }
}

final _authRefresh = _AuthRefresh();

final appRouter = GoRouter(
  initialLocation: kIsWeb ? '/' : '/onboarding',
  refreshListenable: _authRefresh,
  redirect: (context, state) {
    final user = FirebaseAuth.instance.currentUser;
    final path = state.uri.path;
    final isPublicSiteRoute = path.startsWith('/site/');
    final isWelcomeRoute = path == '/' || path == '/onboarding';
    final isPublicAuthRoute = path == '/sign-in' ||
        path == '/register' ||
        path == '/forgot-password';

    if (user == null) {
      return (isPublicAuthRoute || isPublicSiteRoute || isWelcomeRoute)
          ? null
          : '/sign-in';
    }

    if (isPublicSiteRoute) return null;

    if (!user.emailVerified && path != '/verify-email') {
      return '/verify-email';
    }

    if (user.emailVerified && (isPublicAuthRoute || isWelcomeRoute || path == '/verify-email')) {
      return '/dashboard';
    }

    return null;
  },
  routes: [
    GoRoute(
      path: '/',
      builder: (context, state) => LandingScreen(
        locale: state.uri.queryParameters['lang'] == 'sq' ? 'sq' : 'en',
      ),
    ),
    GoRoute(
      path: '/onboarding',
      builder: (context, state) => OnboardingScreen(
        locale: state.uri.queryParameters['lang'] == 'sq' ? 'sq' : 'en',
      ),
    ),
    GoRoute(
      path: '/site/:slug',
      builder: (context, state) => PublicClubSiteScreen(
        slug: state.pathParameters['slug']!,
      ),
    ),
    GoRoute(
      path: '/sign-in',
      builder: (context, state) => const SignInScreen(),
    ),
    GoRoute(
      path: '/register',
      builder: (context, state) => const RegisterScreen(),
    ),
    GoRoute(
      path: '/forgot-password',
      builder: (context, state) => const ForgotPasswordScreen(),
    ),
    GoRoute(
      path: '/verify-email',
      builder: (context, state) => const VerifyEmailScreen(),
    ),
    GoRoute(
      path: '/dashboard',
      builder: (context, state) => const DashboardScreen(),
    ),
    GoRoute(
      path: '/invite/accept',
      builder: (context, state) => const AcceptClubInvitationScreen(),
    ),
    GoRoute(
      path: '/clubs/create',
      builder: (context, state) => const CreateClubScreen(),
    ),
    GoRoute(
      path: '/clubs/:clubId/leagues',
      builder: (context, state) => MultiClubLeagueScreen(
        clubId: state.pathParameters['clubId']!,
      ),
    ),
    GoRoute(
      path: '/clubs/:clubId/seasons',
      builder: (context, state) => SeasonManagementScreen(
        clubId: state.pathParameters['clubId']!,
      ),
    ),
    GoRoute(
      path: '/clubs/:clubId/performance',
      builder: (context, state) => PlayerPerformanceScreen(
        clubId: state.pathParameters['clubId']!,
      ),
    ),
    GoRoute(
      path: '/clubs/:clubId/matches',
      builder: (context, state) => MatchManagementScreen(
        clubId: state.pathParameters['clubId']!,
      ),
    ),
    GoRoute(
      path: '/clubs/:clubId/attendance',
      builder: (context, state) => TrainingAttendanceScreen(
        clubId: state.pathParameters['clubId']!,
      ),
    ),
    GoRoute(
      path: '/clubs/:clubId/coaches',
      builder: (context, state) => CoachProfilesScreen(
        clubId: state.pathParameters['clubId']!,
      ),
    ),
    GoRoute(
      path: '/clubs/:clubId/training',
      builder: (context, state) => TrainingScheduleScreen(
        clubId: state.pathParameters['clubId']!,
      ),
    ),
    GoRoute(
      path: '/clubs/:clubId/players',
      builder: (context, state) => PlayerManagementScreen(
        clubId: state.pathParameters['clubId']!,
      ),
    ),
    GoRoute(
      path: '/clubs/:clubId/teams',
      builder: (context, state) => TeamManagementScreen(
        clubId: state.pathParameters['clubId']!,
      ),
    ),
    GoRoute(
      path: '/clubs/:clubId/website',
      builder: (context, state) => WebsiteBuilderScreen(
        clubId: state.pathParameters['clubId']!,
        initialName: state.uri.queryParameters['name'] ?? '',
      ),
    ),
    GoRoute(
      path: '/clubs/:clubId/members',
      builder: (context, state) => MemberManagementScreen(
        clubId: state.pathParameters['clubId']!,
      ),
    ),
    GoRoute(
      path: '/clubs/:clubId/invite',
      builder: (context, state) => InviteMemberScreen(
        clubId: state.pathParameters['clubId']!,
      ),
    ),
    GoRoute(
      path: '/clubs/:clubId',
      builder: (context, state) => ClubWorkspaceScreen(
        clubId: state.pathParameters['clubId']!,
      ),
    ),
  ],
);
