import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/utils/duration_format.dart';
import '../../../../core/widgets/glass_surface.dart';
import '../../../../core/widgets/progress_bar.dart';
import '../../../../core/widgets/app_buttons.dart';
import '../../../providers/platform_providers.dart';
import '../../../providers/player_providers.dart';
import 'cast_sheet.dart';
import 'track_menu.dart';

/// The player chrome: a back button and title at the top, and the glass
/// transport bar at the bottom — the design's player artboard.
class PlayerControls extends ConsumerWidget {
  const PlayerControls({
    required this.state,
    required this.onClose,
    this.compact = false,
    super.key,
  });

  final PlayerState state;
  final VoidCallback onClose;
  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final padding = MediaQuery.paddingOf(context);

    return Padding(
      padding: EdgeInsets.fromLTRB(
        compact ? 16 : 30,
        padding.top + (compact ? 14 : 26),
        compact ? 16 : 30,
        padding.bottom + (compact ? 16 : 26),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _TopBar(state: state, onClose: onClose, compact: compact),
          const Spacer(),
          _TransportBar(state: state, compact: compact),
        ],
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({
    required this.state,
    required this.onClose,
    required this.compact,
  });

  final PlayerState state;
  final VoidCallback onClose;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final media = state.media;

    return Row(
      children: [
        GlassIconButton(
          icon: Icons.arrow_back_ios_new_rounded,
          size: compact ? 38 : 42,
          iconSize: compact ? 15 : 18,
          tooltip: 'Volver',
          onPressed: onClose,
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                media?.title ?? '',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppType.body(
                  size: compact ? 15 : 17,
                  weight: FontWeight.w600,
                  height: 1.2,
                ),
              ),
              const SizedBox(height: 3),
              MonoLabel(
                [
                  if (media?.subtitle != null) media!.subtitle!,
                  if (media?.qualityLabel != null) media!.qualityLabel!,
                  if (state.isLive) 'Directo',
                ].join(' · '),
                size: 10,
                letterSpacingEm: 0.16,
                color: Colors.white.withValues(alpha: 0.45),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _TransportBar extends ConsumerWidget {
  const _TransportBar({required this.state, required this.compact});

  final PlayerState state;
  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final controller = ref.read(playerControllerProvider.notifier);
    // Only a television autofocuses a control. Desktop and mobile drive the
    // player from `PlayerScreen`'s key handler with nothing visibly focused,
    // and `PlayerScreen` parks focus on its own scope there instead.
    final tv = ref.watch(deviceClassProvider).isTv;

    return GlassSurface(
      radius: AppRadius.surface,
      fill: AppColors.glassRaised,
      borderColor: AppColors.borderStrong,
      padding: EdgeInsets.fromLTRB(
        compact ? 20 : 26,
        compact ? 18 : 22,
        compact ? 20 : 26,
        compact ? 20 : 20,
      ),
      shadows: const [
        BoxShadow(
          color: Color(0x99000000),
          blurRadius: 80,
          offset: Offset(0, 30),
        ),
      ],
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _ScrubRow(state: state, compact: compact),
          SizedBox(height: compact ? 16 : 18),
          if (compact)
            _CompactTransport(state: state, controller: controller, tv: tv)
          else
            _WideTransport(state: state, controller: controller, tv: tv),
        ],
      ),
    );
  }
}

class _ScrubRow extends ConsumerWidget {
  const _ScrubRow({required this.state, required this.compact});

  final PlayerState state;
  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final controller = ref.read(playerControllerProvider.notifier);

    // A live stream has no timeline; the design's slot becomes a live badge.
    if (state.isLive) {
      return Row(
        children: [
          const LiveBadge(),
          const SizedBox(width: 14),
          Expanded(
            child: Container(
              height: 6,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    AppColors.amberDeep.withValues(alpha: 0.5),
                    AppColors.amberDeep.withValues(alpha: 0.08),
                  ],
                ),
                borderRadius: const BorderRadius.all(AppRadius.pill),
              ),
            ),
          ),
          const SizedBox(width: 14),
          MonoLabel(
            'En emisión',
            size: 11,
            color: Colors.white.withValues(alpha: 0.5),
          ),
        ],
      );
    }

    return Row(
      children: [
        SizedBox(
          width: compact ? 52 : 64,
          child: Text(
            formatTimecode(state.position),
            style: AppType.mono(
              size: compact ? 11 : 12,
              letterSpacingEm: 0.06,
              color: Colors.white.withValues(alpha: 0.62),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: ScrubBar(
            fraction: state.progressFraction,
            enabled: state.isSeekable,
            height: compact ? 9 : 10,
            onSeek: (fraction) => controller.seek(state.duration * fraction),
          ),
        ),
        const SizedBox(width: 12),
        SizedBox(
          width: compact ? 52 : 64,
          child: Text(
            '-${formatTimecode(state.remaining)}',
            textAlign: TextAlign.right,
            style: AppType.mono(
              size: compact ? 11 : 12,
              letterSpacingEm: 0.06,
              color: Colors.white.withValues(alpha: 0.35),
            ),
          ),
        ),
      ],
    );
  }
}

class _WideTransport extends StatelessWidget {
  const _WideTransport({
    required this.state,
    required this.controller,
    required this.tv,
  });

  final PlayerState state;
  final PlayerController controller;
  final bool tv;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      GlassIconButton(
        icon: Icons.replay_10_rounded,
        tooltip: 'Retroceder 10 s (←)',
        onPressed: state.isSeekable
            ? () => controller.skip(const Duration(seconds: -10))
            : null,
      ),
      const SizedBox(width: 12),
      AmberPlayButton(
        isPlaying: state.isPlaying,
        onPressed: controller.togglePlay,
        // The one control a remote user expects to find focus on when the
        // player opens, and the anchor directional traversal needs: a node
        // with a real rect in the middle of the transport bar.
        autofocus: tv,
      ),
      const SizedBox(width: 12),
      GlassIconButton(
        icon: Icons.forward_10_rounded,
        tooltip: 'Avanzar 10 s (→)',
        onPressed: state.isSeekable
            ? () => controller.skip(const Duration(seconds: 10))
            : null,
      ),
      const SizedBox(width: 22),
      Icon(
        state.volume <= 0 ? Icons.volume_off_rounded : Icons.volume_up_rounded,
        size: 17,
        color: Colors.white.withValues(alpha: 0.7),
      ),
      const SizedBox(width: 10),
      VolumeSlider(volume: state.volume, onChanged: controller.setVolume),

      const Spacer(),

      if (state.media?.qualityLabel != null) ...[
        _InfoChip(label: state.media!.qualityLabel!, accent: true),
        const SizedBox(width: 9),
      ],
      if (state.media?.languageLabel != null) ...[
        _InfoChip(label: '${state.media!.languageLabel} · Audio'),
        const SizedBox(width: 9),
      ],
      const CastButton(),
      const SizedBox(width: 9),
      TrackMenuButton(tracks: state.tracks),
      if (!state.tracks.isEmpty) const SizedBox(width: 9),
      GlassIconButton(
        icon: state.isFullscreen
            ? Icons.fullscreen_exit_rounded
            : Icons.fullscreen_rounded,
        size: 42,
        tooltip: 'Pantalla completa (F)',
        onPressed: controller.toggleFullscreen,
      ),
    ],
  );
}

class _CompactTransport extends StatelessWidget {
  const _CompactTransport({
    required this.state,
    required this.controller,
    required this.tv,
  });

  final PlayerState state;
  final PlayerController controller;
  final bool tv;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      GlassIconButton(
        icon: Icons.replay_10_rounded,
        size: 40,
        iconSize: 18,
        onPressed: state.isSeekable
            ? () => controller.skip(const Duration(seconds: -10))
            : null,
      ),
      const SizedBox(width: 22),
      AmberPlayButton(
        isPlaying: state.isPlaying,
        size: 58,
        onPressed: controller.togglePlay,
        autofocus: tv,
      ),
      const SizedBox(width: 22),
      GlassIconButton(
        icon: Icons.forward_10_rounded,
        size: 40,
        iconSize: 18,
        onPressed: state.isSeekable
            ? () => controller.skip(const Duration(seconds: 10))
            : null,
      ),
      const SizedBox(width: 22),
      const CastButton(compact: true),
      if (!state.tracks.isEmpty) ...[
        const SizedBox(width: 12),
        TrackMenuButton(tracks: state.tracks, compact: true),
      ],
    ],
  );
}

class _InfoChip extends StatelessWidget {
  const _InfoChip({required this.label, this.accent = false});

  final String label;
  final bool accent;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
    decoration: BoxDecoration(
      color: accent
          ? AppColors.cyan.withValues(alpha: 0.12)
          : Colors.white.withValues(alpha: 0.06),
      borderRadius: BorderRadius.circular(12),
      border: Border.all(
        color: accent
            ? AppColors.cyan.withValues(alpha: 0.3)
            : AppColors.borderSubtle,
      ),
    ),
    child: Text(
      label.toUpperCase(),
      style: AppType.mono(
        size: 10,
        letterSpacingEm: 0.14,
        color: accent
            ? AppColors.cyanBright
            : Colors.white.withValues(alpha: 0.7),
      ),
    ),
  );
}
