import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app_destination.dart';

/// Which top-level section is showing.
class NavigationNotifier extends Notifier<AppDestination> {
  @override
  AppDestination build() => AppDestination.home;

  void go(AppDestination destination) => state = destination;
}

final navigationProvider =
    NotifierProvider<NavigationNotifier, AppDestination>(
      NavigationNotifier.new,
    );

/// True while the fullscreen player is covering the shell.
///
/// Kept separate from [navigationProvider] so that closing the player returns
/// the user to whatever section they launched it from.
class PlayerVisibilityNotifier extends Notifier<bool> {
  @override
  bool build() => false;

  void show() => state = true;

  void hide() => state = false;
}

final playerVisibleProvider =
    NotifierProvider<PlayerVisibilityNotifier, bool>(
      PlayerVisibilityNotifier.new,
    );
