import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/responsive.dart';
import '../../core/widgets/aura_background.dart';
import '../../core/widgets/tv_safe_area.dart';
import '../providers/platform_providers.dart';
import '../providers/player_providers.dart';
import '../providers/playlist_providers.dart';
import '../providers/settings_providers.dart';
import '../screens/channels/channels_screen.dart';
import '../screens/favorites/favorites_screen.dart';
import '../screens/home/home_screen.dart';
import '../screens/onboarding/onboarding_screen.dart';
import '../screens/player/player_screen.dart';
import '../screens/search/search_sheet.dart';
import '../screens/settings/settings_screen.dart';
import '../screens/vod/vod_screen.dart';
import 'app_destination.dart';
import 'navigation_provider.dart';
import 'app_rail.dart';
import 'app_tab_bar.dart';
import 'app_top_bar.dart';

/// The app's root layout.
///
/// One widget tree serves every platform; the only thing that changes with
/// width is whether navigation is a left rail or a floating bottom tab bar.
/// The player is layered over the whole shell rather than pushed as a route,
/// which is what lets it fade in over the current section like the design's
/// player artboard.
class AppShell extends ConsumerWidget {
  const AppShell({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode = Breakpoints.of(context);
    final deviceClass = ref.watch(deviceClassProvider);
    // A television always gets the rail. Its reported width is unreliable —
    // density varies between panels and sticks — and the floating bottom tab
    // bar is unreachable in a ten-foot layout anyway.
    final usesRail = mode.usesRail || deviceClass.isTv;
    final destination = ref.watch(navigationProvider);
    final playerVisible = ref.watch(playerVisibleProvider);
    final hasNoPlaylists = ref.watch(hasNoPlaylistsProvider);

    // Drop a stale selection when its playlist is deleted elsewhere.
    ref.listen(playlistsProvider, (previous, next) {
      final playlists = next.valueOrNull;
      final active = ref.read(activePlaylistIdProvider);
      if (playlists != null &&
          active != null &&
          !playlists.any((p) => p.id == active)) {
        ref.read(settingsProvider.notifier).forgetPlaylist(active);
      }
    });

    return PopScope(
      // The app has no router: the shell is one screen with a layered player,
      // so the framework has nothing to pop and BACK would leave the app
      // outright. Every level of "back" is therefore handled here.
      canPop: false,
      // `async` on purpose: close() must be awaited before hiding, or the
      // player UI vanishes while playback is still winding down.
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;

        // 1. The player is layered over everything: close it first.
        if (ref.read(playerVisibleProvider)) {
          // close() suspends three times before it reaches _player.stop() —
          // persisting progress, then leaving fullscreen — so firing it
          // unawaited and hiding immediately leaves audio playing behind the
          // shell. Mirrors PlayerScreen._close(), which already gets this
          // right.
          await ref.read(playerControllerProvider.notifier).close();
          ref.read(playerVisibleProvider.notifier).hide();
          return;
        }

        // 2. Anywhere but home returns home, which is what a television
        //    viewer expects from BACK.
        if (ref.read(navigationProvider) != AppDestination.home) {
          ref.read(navigationProvider.notifier).go(AppDestination.home);
          return;
        }

        // 3. Already home: leave. On Android this backgrounds the app and
        //    returns to the launcher.
        SystemNavigator.pop();
      },
      child: Scaffold(
        body: AuraBackground(
          animate: !playerVisible,
          child: Stack(
            children: [
              // The player is a sibling here, not a route, so it shares one
              // `FocusScope` with everything behind it. `PlayerScreen`
              // installs its own scope to keep its D-pad in; this keeps the
              // shell's rail items and cards from being focusable at all while
              // the video is up.
              ExcludeFocus(
                excluding: playerVisible,
                child: TvSafeArea(
                  enabled: deviceClass.isTv,
                  child: hasNoPlaylists
                      ? const OnboardingScreen()
                      : usesRail
                      ? _RailLayout(destination: destination)
                      : _CompactLayout(destination: destination),
                ),
              ),

              // The player covers everything, navigation included, and
              // deliberately ignores the overscan margin: video fills the
              // panel.
              IgnorePointer(
                ignoring: !playerVisible,
                child: AnimatedOpacity(
                  opacity: playerVisible ? 1 : 0,
                  duration: AppMotion.normal,
                  child: playerVisible
                      ? const PlayerScreen()
                      : const SizedBox(),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RailLayout extends ConsumerWidget {
  const _RailLayout({required this.destination});

  final AppDestination destination;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Row(
    children: [
      AppRail(
        current: destination,
        tv: ref.watch(deviceClassProvider).isTv,
        onSelect: (target) =>
            ref.read(navigationProvider.notifier).go(target),
        onSearch: () => showSearchSheet(context),
      ),
      Expanded(
        child: Column(
          children: [
            const AppTopBar(),
            Expanded(child: _SectionSwitcher(destination: destination)),
          ],
        ),
      ),
    ],
  );
}

class _CompactLayout extends ConsumerWidget {
  const _CompactLayout({required this.destination});

  final AppDestination destination;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    return Stack(
      children: [
        Positioned.fill(
          child: MediaQuery.removePadding(
            context: context,
            removeBottom: true,
            child: Padding(
              // Leave room for the floating tab bar.
              padding: EdgeInsets.only(
                bottom: AppSpacing.tabBarHeight + 26 + bottomInset,
              ),
              child: _SectionSwitcher(destination: destination),
            ),
          ),
        ),
        Positioned(
          left: 16,
          right: 16,
          bottom: 18 + bottomInset,
          child: AppTabBar(
            current: destination,
            onSelect: (target) =>
                ref.read(navigationProvider.notifier).go(target),
          ),
        ),
      ],
    );
  }
}

/// Cross-fades between sections, keeping each one's scroll position alive.
class _SectionSwitcher extends StatelessWidget {
  const _SectionSwitcher({required this.destination});

  final AppDestination destination;

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
    duration: AppMotion.normal,
    switchInCurve: AppMotion.spatial,
    transitionBuilder: (child, animation) => FadeTransition(
      opacity: animation,
      child: SlideTransition(
        position: Tween(
          begin: const Offset(0, 0.012),
          end: Offset.zero,
        ).animate(animation),
        child: child,
      ),
    ),
    child: KeyedSubtree(
      key: ValueKey(destination),
      child: switch (destination) {
        AppDestination.home => const HomeScreen(),
        AppDestination.channels => const ChannelsScreen(),
        AppDestination.vod => const VodScreen(),
        AppDestination.favorites => const FavoritesScreen(),
        AppDestination.settings => const SettingsScreen(),
      },
    ),
  );
}
