import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_typography.dart';
import '../../domain/entities/playlist_entity.dart';
import '../providers/playlist_providers.dart';
import '../providers/settings_providers.dart';

/// Chooses which playlist the whole app is scoped to.
///
/// Every browsing provider reads [activePlaylistIdProvider], so switching here
/// re-scopes Home, Canales, Cine, Mi lista and search in one move. The choice
/// is persisted, so the app reopens on the same list.
class PlaylistSwitcher extends ConsumerWidget {
  const PlaylistSwitcher({this.compact = false, super.key});

  /// Mobile variant: smaller type, no channel count.
  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final playlists = ref.watch(playlistsProvider).valueOrNull ?? const [];
    // With a single list there is nothing to switch between.
    if (playlists.length < 2) return const SizedBox.shrink();

    final activeId = ref.watch(activePlaylistIdProvider);
    final active = playlists.where((p) => p.id == activeId).firstOrNull;

    return _SwitcherButton(
      label: active?.name ?? 'Todas las listas',
      detail: compact
          ? null
          : (active == null
                ? '${playlists.length} listas'
                : '${active.totalItems} elementos'),
      compact: compact,
      onSelected: (id) =>
          ref.read(settingsProvider.notifier).setActivePlaylist(id),
      playlists: playlists,
      activeId: activeId,
    );
  }
}

class _SwitcherButton extends StatelessWidget {
  const _SwitcherButton({
    required this.label,
    required this.detail,
    required this.compact,
    required this.onSelected,
    required this.playlists,
    required this.activeId,
  });

  final String label;
  final String? detail;
  final bool compact;
  final ValueChanged<int?> onSelected;
  final List<PlaylistEntity> playlists;
  final int? activeId;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: 'Lista activa: $label',
    child: PopupMenuButton<int?>(
      tooltip: 'Cambiar de lista',
      position: PopupMenuPosition.under,
      color: const Color(0xFF14141A),
      elevation: 18,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: AppColors.borderStrong),
      ),
      onSelected: onSelected,
      itemBuilder: (context) => [
        _item(
          value: null,
          title: 'Todas las listas',
          subtitle: 'Mezcla el contenido de las ${playlists.length} listas',
          selected: activeId == null,
        ),
        const PopupMenuDivider(),
        for (final playlist in playlists)
          _item(
            value: playlist.id,
            title: playlist.name,
            subtitle:
                '${playlist.channelCount} canales · '
                '${playlist.movieCount} pelis · '
                '${playlist.seriesCount} series',
            selected: activeId == playlist.id,
          ),
      ],
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: compact ? 12 : 15,
          vertical: compact ? 7 : 8,
        ),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.05),
          borderRadius: const BorderRadius.all(AppRadius.pill),
          border: Border.all(color: AppColors.borderSubtle),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                // Amber when scoped to one list, cyan when showing everything.
                color: activeId == null
                    ? AppColors.cyan
                    : AppColors.amberLight,
                boxShadow: [
                  BoxShadow(
                    color:
                        (activeId == null
                                ? AppColors.cyan
                                : AppColors.amberLight)
                            .withValues(alpha: 0.8),
                    blurRadius: 10,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 9),
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: compact ? 150 : 200),
              child: Text(
                label,
                overflow: TextOverflow.ellipsis,
                maxLines: 1,
                style: AppType.body(
                  size: compact ? 12 : 13,
                  weight: FontWeight.w500,
                  height: 1.2,
                  color: Colors.white.withValues(alpha: 0.85),
                ),
              ),
            ),
            if (detail != null) ...[
              const SizedBox(width: 9),
              Text(
                detail!,
                style: AppType.mono(
                  size: 10,
                  letterSpacingEm: 0.1,
                  color: Colors.white.withValues(alpha: 0.35),
                ),
              ),
            ],
            const SizedBox(width: 6),
            Icon(
              Icons.expand_more_rounded,
              size: 16,
              color: Colors.white.withValues(alpha: 0.45),
            ),
          ],
        ),
      ),
    ),
  );

  PopupMenuItem<int?> _item({
    required int? value,
    required String title,
    required String subtitle,
    required bool selected,
  }) => PopupMenuItem<int?>(
    value: value,
    child: Row(
      children: [
        SizedBox(
          width: 22,
          child: selected
              ? const Icon(
                  Icons.check_rounded,
                  size: 16,
                  color: AppColors.amberLight,
                )
              : null,
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                title,
                overflow: TextOverflow.ellipsis,
                style: AppType.body(
                  size: 13.5,
                  weight: selected ? FontWeight.w600 : FontWeight.w400,
                  height: 1.25,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                overflow: TextOverflow.ellipsis,
                style: AppType.mono(
                  size: 9.5,
                  letterSpacingEm: 0.08,
                  color: Colors.white.withValues(alpha: 0.38),
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}
