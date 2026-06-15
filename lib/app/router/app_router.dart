import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants/app_constants.dart';
import '../../features/auth/presentation/controllers/auth_controller.dart';
import '../../features/auth/presentation/pages/account_page.dart';
import '../../features/auth/presentation/pages/email_confirmation_page.dart';
import '../../features/auth/presentation/pages/login_page.dart';
import '../../features/auth/presentation/pages/register_page.dart';
import '../../features/calendar/presentation/pages/calendar_page.dart';
import '../../features/countdown/presentation/pages/countdown_page.dart';
import '../../features/home/presentation/pages/home_page.dart';
import '../../features/music/presentation/pages/music_page.dart';
import '../../features/pairing/presentation/controllers/pairing_controller.dart';
import '../../features/pairing/presentation/pages/create_pairing_page.dart';
import '../../features/pairing/presentation/pages/join_pairing_page.dart';
import '../../features/pairing/presentation/pages/pairing_invite_page.dart';
import '../../features/pairing/presentation/pages/pairing_page.dart';
import '../../features/story_map/presentation/pages/story_map_page.dart';
import '../../features/timeline/presentation/pages/timeline_page.dart';
import '../../features/whiteboard/presentation/pages/whiteboard_page.dart';
import '../../features/wishlist/presentation/pages/wishlist_page.dart';
import '../widgets/main_scaffold.dart';
import 'app_access.dart';
import 'system_pages.dart';

final appRouterProvider = Provider<GoRouter>((ref) {
  final refreshNotifier = _RouterRefreshNotifier();
  ref
    ..onDispose(refreshNotifier.dispose)
    ..listen(authControllerProvider, (_, __) => refreshNotifier.notify())
    ..listen(pairingControllerProvider, (_, __) => refreshNotifier.notify());

  return GoRouter(
    initialLocation: AppRoutes.bootstrapping,
    refreshListenable: refreshNotifier,
    redirect: (context, state) {
      final decision = decideAppAccess(
        authState: ref.read(authControllerProvider),
        pairingState: ref.read(pairingControllerProvider),
        location: state.uri.toString(),
      );
      return decision.redirectLocation;
    },
    errorBuilder: (context, state) => const HomePage(),
    routes: <RouteBase>[
      GoRoute(
        path: AppRoutes.configurationRequired,
        builder: (context, state) => const ConfigurationRequiredPage(),
      ),
      GoRoute(
        path: AppRoutes.bootstrapping,
        builder: (context, state) => const BootstrappingPage(),
      ),
      GoRoute(
        path: AppRoutes.login,
        builder: (context, state) => const LoginPage(),
      ),
      GoRoute(
        path: AppRoutes.register,
        builder: (context, state) => const RegisterPage(),
      ),
      GoRoute(
        path: AppRoutes.emailConfirmation,
        builder: (context, state) => const EmailConfirmationPage(),
      ),
      GoRoute(
        path: AppRoutes.pairing,
        builder: (context, state) => const PairingPage(),
      ),
      GoRoute(
        path: AppRoutes.pairingCreate,
        builder: (context, state) => const CreatePairingPage(),
      ),
      GoRoute(
        path: AppRoutes.pairingJoin,
        builder: (context, state) => const JoinPairingPage(),
      ),
      GoRoute(
        path: AppRoutes.pairingInvite,
        builder: (context, state) => const PairingInvitePage(),
      ),
      GoRoute(
        path: AppRoutes.pairingError,
        builder: (context, state) => const PairingErrorPage(),
      ),
      ShellRoute(
        builder: (context, state, child) {
          return MainScaffold(child: child);
        },
        routes: <RouteBase>[
          GoRoute(
            path: AppRoutes.home,
            pageBuilder: (context, state) => const NoTransitionPage<void>(
              child: HomePage(),
            ),
          ),
          GoRoute(
            path: AppRoutes.account,
            pageBuilder: (context, state) => const NoTransitionPage<void>(
              child: AccountPage(),
            ),
          ),
          GoRoute(
            path: AppRoutes.countdown,
            pageBuilder: (context, state) => const NoTransitionPage<void>(
              child: CountdownPage(),
            ),
          ),
          GoRoute(
            path: AppRoutes.music,
            pageBuilder: (context, state) => const NoTransitionPage<void>(
              child: MusicPage(),
            ),
          ),
          GoRoute(
            path: AppRoutes.calendar,
            pageBuilder: (context, state) => const NoTransitionPage<void>(
              child: CalendarPage(),
            ),
          ),
          GoRoute(
            path: AppRoutes.timeline,
            pageBuilder: (context, state) => const NoTransitionPage<void>(
              child: TimelinePage(),
            ),
          ),
          GoRoute(
            path: AppRoutes.storyMap,
            pageBuilder: (context, state) => const NoTransitionPage<void>(
              child: StoryMapPage(),
            ),
          ),
          GoRoute(
            path: AppRoutes.whiteboard,
            pageBuilder: (context, state) => const NoTransitionPage<void>(
              child: WhiteboardPage(),
            ),
          ),
          GoRoute(
            path: AppRoutes.wishlist,
            pageBuilder: (context, state) => const NoTransitionPage<void>(
              child: WishlistPage(),
            ),
          ),
        ],
      ),
    ],
  );
});

class _RouterRefreshNotifier extends ChangeNotifier {
  void notify() => notifyListeners();
}
