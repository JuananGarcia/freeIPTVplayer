import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/focus_ring.dart';
import '../../../../core/widgets/focusable.dart';
import '../../../../core/widgets/glass_surface.dart';
import '../../../providers/player_providers.dart';

/// The player's audio / subtitle picker.
///
/// Only offered when the stream actually carries a choice — most live IPTV
/// channels are single-track, and a dead button is worse than no button.
class TrackMenuButton extends ConsumerWidget {
  const TrackMenuButton({
    required this.tracks,
    this.compact = false,
    super.key,
  });

  final PlayerTracks tracks;
  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (tracks.isEmpty) return const SizedBox.shrink();

    final size = compact ? 40.0 : 42.0;

    return Tooltip(
      message: 'Audio y subtítulos',
      child: Focusable(
        onTap: () => _open(context, ref),
        builder: (context, state) => Semantics(
          button: true,
          label: 'Audio y subtítulos',
          child: FocusRing(
            visible: state.focused,
            radius: Radius.circular(size * 0.32),
            child: Container(
              width: size,
              height: size,
              decoration: BoxDecoration(
                color: AppColors.glassChip,
                borderRadius: BorderRadius.circular(size * 0.32),
                border: Border.all(color: AppColors.borderSubtle),
              ),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Icon(
                    Icons.subtitles_rounded,
                    size: compact ? 17 : 18,
                    color: Colors.white.withValues(alpha: 0.82),
                  ),
                  // A cyan pip signals that subtitles are currently on.
                  if (!tracks.subtitlesOff)
                    Positioned(
                      right: 7,
                      bottom: 7,
                      child: Container(
                        width: 5,
                        height: 5,
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          color: AppColors.cyan,
                          boxShadow: [
                            BoxShadow(color: AppColors.cyan, blurRadius: 8),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _open(BuildContext context, WidgetRef ref) {
    // Keep the chrome awake while the sheet is up.
    ref.read(playerControllerProvider.notifier).wake();
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: 0.5),
      isScrollControlled: true,
      builder: (context) => const TrackMenuSheet(),
    );
  }
}

/// Shown via `showModalBottomSheet` (see `TrackMenuButton._open`), which —
/// like any `ModalRoute` — installs its own `FocusScope`, so no explicit one
/// is needed here to keep the D-pad from escaping to the player behind it.
class TrackMenuSheet extends ConsumerWidget {
  const TrackMenuSheet({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tracks = ref.watch(playerControllerProvider.select((s) => s.tracks));
    final controller = ref.read(playerControllerProvider.notifier);
    final maxHeight = MediaQuery.sizeOf(context).height * 0.7;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxHeight, maxWidth: 520),
        child: GlassSurface(
          radius: AppRadius.bar,
          fill: const Color(0xFF101014).withValues(alpha: 0.94),
          borderColor: AppColors.borderStrong,
          shadows: const [
            BoxShadow(
              color: Color(0xB3000000),
              blurRadius: 80,
              offset: Offset(0, 26),
            ),
          ],
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(22, 22, 22, 26),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Text(
                      'Audio y subtítulos',
                      style: AppType.display(
                        size: 20,
                        weight: FontWeight.w500,
                        letterSpacingEm: -0.02,
                      ),
                    ),
                    const Spacer(),
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close_rounded),
                      color: Colors.white.withValues(alpha: 0.5),
                      tooltip: 'Cerrar',
                      // First control in the sheet, so the D-pad has
                      // somewhere deterministic to land the moment it opens.
                      autofocus: true,
                    ),
                  ],
                ),

                if (tracks.hasAudioChoice) ...[
                  const SizedBox(height: 10),
                  _GroupLabel(text: 'Pista de audio'),
                  const SizedBox(height: 10),
                  for (final track in tracks.audio)
                    _TrackTile(
                      label: trackLabel(track),
                      selected: track.id == tracks.selectedAudioId,
                      onTap: () {
                        controller.selectAudioTrack(track);
                        Navigator.of(context).pop();
                      },
                    ),
                ],

                if (tracks.hasSubtitleChoice) ...[
                  const SizedBox(height: 22),
                  _GroupLabel(text: 'Subtítulos'),
                  const SizedBox(height: 10),
                  _TrackTile(
                    label: 'Desactivados',
                    selected: tracks.subtitlesOff,
                    onTap: () {
                      controller.disableSubtitles();
                      Navigator.of(context).pop();
                    },
                  ),
                  for (final track in tracks.subtitle)
                    if (track.id != 'no')
                      _TrackTile(
                        label: trackLabel(track),
                        selected: track.id == tracks.selectedSubtitleId,
                        onTap: () {
                          controller.selectSubtitleTrack(track);
                          Navigator.of(context).pop();
                        },
                      ),
                ],

                if (tracks.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 24),
                    child: Text(
                      'Este stream solo ofrece una pista de audio y ningún '
                      'subtítulo.',
                      style: AppType.body(color: AppColors.foregroundMuted),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _GroupLabel extends StatelessWidget {
  const _GroupLabel({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text.toUpperCase(),
    style: AppType.mono(
      size: 10,
      letterSpacingEm: 0.2,
      color: Colors.white.withValues(alpha: 0.4),
    ),
  );
}

class _TrackTile extends StatefulWidget {
  const _TrackTile({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  State<_TrackTile> createState() => _TrackTileState();
}

class _TrackTileState extends State<_TrackTile> {
  // Already a focus stop via `InkWell` below — this only observes it to
  // drive the ring, the same pattern as `AmberButton`.
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final label = widget.label;
    final selected = widget.selected;

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Focus(
        canRequestFocus: false,
        skipTraversal: true,
        onFocusChange: (value) {
          if (value != _focused) setState(() => _focused = value);
        },
        child: FocusRing(
          visible: _focused,
          radius: AppRadius.control,
          child: Material(
            color: selected
                ? AppColors.cyan.withValues(alpha: 0.10)
                : Colors.white.withValues(alpha: 0.04),
            borderRadius: BorderRadius.circular(13),
            child: InkWell(
              borderRadius: BorderRadius.circular(13),
              onTap: widget.onTap,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 13,
                ),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(13),
                  border: Border.all(
                    color: selected
                        ? AppColors.cyan.withValues(alpha: 0.4)
                        : Colors.transparent,
                  ),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppType.body(
                          size: 14,
                          weight: selected ? FontWeight.w600 : FontWeight.w400,
                          height: 1.2,
                          color: selected
                              ? AppColors.cyanBright
                              : AppColors.foreground,
                        ),
                      ),
                    ),
                    if (selected)
                      const Icon(
                        Icons.check_rounded,
                        size: 17,
                        color: AppColors.cyanBright,
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
