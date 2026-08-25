import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/glass_surface.dart';
import '../../../../core/widgets/app_buttons.dart';
import '../../../../core/widgets/focus_ring.dart';
import '../../../../core/widgets/focusable.dart';
import '../../../../domain/entities/cast_device.dart';
import '../../../providers/cast_providers.dart';
import '../../../providers/player_providers.dart';

/// The "send to TV" button in the player chrome.
class CastButton extends ConsumerWidget {
  const CastButton({this.compact = false, super.key});

  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final casting = ref.watch(isCastingProvider);
    final size = compact ? 40.0 : 42.0;

    return Tooltip(
      message: casting ? 'Reproduciendo en la TV' : 'Enviar a la TV',
      child: Focusable(
        onTap: () => showCastSheet(context, ref),
        builder: (context, state) => Semantics(
          button: true,
          label: 'Enviar a la televisión',
          child: FocusRing(
            visible: state.focused,
            radius: Radius.circular(size * 0.32),
            child: AnimatedContainer(
              duration: AppMotion.fast,
              width: size,
              height: size,
              decoration: BoxDecoration(
                color: casting
                    ? AppColors.cyan.withValues(alpha: 0.16)
                    : AppColors.glassChip,
                borderRadius: BorderRadius.circular(size * 0.32),
                border: Border.all(
                  color: casting
                      ? AppColors.cyan.withValues(alpha: 0.45)
                      : AppColors.borderSubtle,
                ),
              ),
              child: Icon(
                casting ? Icons.cast_connected_rounded : Icons.cast_rounded,
                size: compact ? 17 : 18,
                color: casting
                    ? AppColors.cyanBright
                    : Colors.white.withValues(alpha: 0.82),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

void showCastSheet(BuildContext context, WidgetRef ref) {
  // Kick off a sweep as the sheet opens; the list fills in progressively.
  ref.read(castScanningProvider.notifier).scan();
  ref.read(playerControllerProvider.notifier).wake();

  showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black.withValues(alpha: 0.5),
    isScrollControlled: true,
    builder: (context) => const CastSheet(),
  );
}

/// Device picker and, once connected, the remote's own transport controls.
/// Shown via `showModalBottomSheet` (see [showCastSheet]), which — like any
/// `ModalRoute` — installs its own `FocusScope`, so no explicit one is
/// needed here to keep the D-pad from escaping to the player behind it.
class CastSheet extends ConsumerWidget {
  const CastSheet({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final devices = ref.watch(castDevicesProvider).valueOrNull ?? const [];
    final scanning = ref.watch(castScanningProvider);
    final session = ref.watch(castSessionProvider).valueOrNull;
    final maxHeight = MediaQuery.sizeOf(context).height * 0.75;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxHeight, maxWidth: 560),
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
                      'Enviar a la TV',
                      style: AppType.display(
                        size: 20,
                        weight: FontWeight.w500,
                        letterSpacingEm: -0.02,
                      ),
                    ),
                    const SizedBox(width: 12),
                    if (scanning)
                      const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: AppColors.cyan,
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

                if (session != null && session.isActive) ...[
                  const SizedBox(height: 12),
                  _ActiveSession(session: session),
                  const SizedBox(height: 20),
                ],

                const SizedBox(height: 6),
                _GroupLabel(
                  text: session != null && session.isActive
                      ? 'Cambiar de dispositivo'
                      : 'Dispositivos en tu red',
                ),
                const SizedBox(height: 12),

                if (devices.isEmpty)
                  _EmptyState(scanning: scanning)
                else
                  for (final device in devices)
                    _DeviceTile(
                      device: device,
                      connected: session?.device.id == device.id,
                      onTap: () => _cast(context, ref, device),
                    ),

                const SizedBox(height: 16),
                Row(
                  children: [
                    GhostButton(
                      label: scanning ? 'Buscando…' : 'Buscar de nuevo',
                      icon: Icons.refresh_rounded,
                      onPressed: scanning
                          ? null
                          : () =>
                                ref.read(castScanningProvider.notifier).scan(),
                    ),
                    const Spacer(),
                    if (session != null && session.isActive)
                      GhostButton(
                        label: 'Desconectar',
                        icon: Icons.stop_rounded,
                        onPressed: () async {
                          await ref.read(castRepositoryProvider).disconnect();
                          if (context.mounted) Navigator.of(context).pop();
                        },
                      ),
                  ],
                ),

                const SizedBox(height: 18),
                const _CoverageNote(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _cast(
    BuildContext context,
    WidgetRef ref,
    CastDevice device,
  ) async {
    final media = ref.read(playerControllerProvider).media;
    if (media == null) return;

    final messenger = ScaffoldMessenger.maybeOf(context);
    final navigator = Navigator.of(context);

    try {
      // Stop local playback so the stream is not pulled twice.
      await ref.read(playerControllerProvider.notifier).pauseForCast();
      await ref.read(castRepositoryProvider).castTo(device, media);
      navigator.pop();
      messenger?.showSnackBar(
        SnackBar(
          content: Text('Reproduciendo en «${device.name}»'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (error) {
      messenger?.showSnackBar(
        SnackBar(content: Text('$error'), behavior: SnackBarBehavior.floating),
      );
    }
  }
}

class _ActiveSession extends ConsumerWidget {
  const _ActiveSession({required this.session});

  final CastSession session;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repository = ref.read(castRepositoryProvider);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.cyan.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.cyan.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              const Icon(
                Icons.cast_connected_rounded,
                size: 18,
                color: AppColors.cyanBright,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  session.device.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppType.body(
                    size: 15,
                    weight: FontWeight.w600,
                    height: 1.2,
                  ),
                ),
              ),
            ],
          ),
          if (session.title != null) ...[
            const SizedBox(height: 6),
            Text(
              session.title!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppType.body(size: 13, color: AppColors.foregroundMuted),
            ),
          ],
          if (session.errorMessage != null) ...[
            const SizedBox(height: 8),
            Text(
              session.errorMessage!,
              style: AppType.body(size: 12.5, color: AppColors.amberSoft),
            ),
          ],
          const SizedBox(height: 14),
          Row(
            children: [
              GlassIconButton(
                icon: Icons.replay_10_rounded,
                size: 38,
                iconSize: 17,
                onPressed: () => repository.seek(
                  session.position - const Duration(seconds: 10),
                ),
              ),
              const SizedBox(width: 10),
              AmberPlayButton(
                isPlaying: session.isPlaying,
                size: 46,
                onPressed: () =>
                    session.isPlaying ? repository.pause() : repository.play(),
              ),
              const SizedBox(width: 10),
              GlassIconButton(
                icon: Icons.forward_10_rounded,
                size: 38,
                iconSize: 17,
                onPressed: () => repository.seek(
                  session.position + const Duration(seconds: 10),
                ),
              ),
              const Spacer(),
              if (session.duration > Duration.zero)
                MonoLabel(
                  _clock(session.position),
                  size: 11,
                  color: Colors.white.withValues(alpha: 0.6),
                ),
            ],
          ),
        ],
      ),
    );
  }

  static String _clock(Duration duration) {
    final hours = duration.inHours;
    final minutes = duration.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = duration.inSeconds.remainder(60).toString().padLeft(2, '0');
    return hours > 0 ? '$hours:$minutes:$seconds' : '$minutes:$seconds';
  }
}

class _DeviceTile extends StatefulWidget {
  const _DeviceTile({
    required this.device,
    required this.connected,
    required this.onTap,
  });

  final CastDevice device;
  final bool connected;
  final VoidCallback onTap;

  @override
  State<_DeviceTile> createState() => _DeviceTileState();
}

class _DeviceTileState extends State<_DeviceTile> {
  // Already a focus stop via `InkWell` below — this only observes it to
  // drive the ring, the same pattern as `AmberButton`.
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final device = widget.device;
    final connected = widget.connected;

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
            color: Colors.white.withValues(alpha: 0.04),
            borderRadius: BorderRadius.circular(14),
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: connected ? null : widget.onTap,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 13,
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.tv_rounded,
                      size: 20,
                      color: connected
                          ? AppColors.cyanBright
                          : Colors.white.withValues(alpha: 0.55),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            device.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppType.body(
                              size: 14.5,
                              weight: FontWeight.w500,
                              height: 1.25,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            device.subtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppType.mono(
                              size: 9.5,
                              letterSpacingEm: 0.1,
                              color: Colors.white.withValues(alpha: 0.4),
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (connected)
                      const Icon(
                        Icons.check_rounded,
                        size: 18,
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

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.scanning});

  final bool scanning;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 22),
    child: Text(
      scanning
          ? 'Buscando televisores en tu red…'
          : 'No se ha encontrado ningún televisor. Comprueba que la TV esté '
                'encendida y en la misma red Wi-Fi.',
      style: AppType.body(size: 13.5, color: AppColors.foregroundMuted),
    ),
  );
}

/// States the coverage honestly instead of letting the user hunt for a
/// Chromecast that will never appear.
class _CoverageNote extends ConsumerWidget {
  const _CoverageNote();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final airplay = ref.watch(supportsAirPlayProvider);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.03),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.borderFaint),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.info_outline_rounded,
            size: 15,
            color: Colors.white.withValues(alpha: 0.35),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              airplay
                  ? 'Televisores DLNA (Samsung, LG, Sony, Philips…) y Apple TV '
                        'por AirPlay. AirPlay reproduce HLS y MP4: para un '
                        '.mkv, usa un televisor DLNA. Chromecast requiere el '
                        'SDK de Google y todavía no está incluido.'
                  : 'La lista muestra televisores DLNA (Samsung, LG, Sony, '
                        'Philips…). Chromecast requiere el SDK de Google y '
                        'todavía no está incluido.',
              style: AppType.body(
                size: 11.5,
                height: 1.5,
                color: Colors.white.withValues(alpha: 0.45),
              ),
            ),
          ),
        ],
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
