import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants/app_constants.dart';
import '../../features/calendar/presentation/pages/calendar_page.dart';
import '../../features/countdown/presentation/pages/countdown_page.dart';
import '../../features/home/presentation/pages/home_page.dart';
import '../../features/music/presentation/pages/music_page.dart';
import '../../features/story_map/presentation/pages/story_map_page.dart';
import '../../features/timeline/presentation/pages/timeline_page.dart';
import '../../features/whiteboard/presentation/pages/whiteboard_page.dart';
import '../../features/wishlist/presentation/pages/wishlist_page.dart';
import '../widgets/main_scaffold.dart';

final appRouterProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: AppRoutes.home,
    routes: <RouteBase>[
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
