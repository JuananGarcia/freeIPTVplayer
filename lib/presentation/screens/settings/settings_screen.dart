import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/duration_format.dart';
import '../../../core/utils/responsive.dart';
import '../../../core/widgets/app_buttons.dart';
import '../../../core/widgets/focus_ring.dart';
import '../../../domain/entities/playlist_entity.dart';
import '../../providers/playlist_providers.dart';
import '../../providers/repository_providers.dart';
import 'widgets/add_playlist_dialog.dart';
import 'widgets/preferences_panel.dart';

/// "Ajustes": playlist management plus a few library-wide actions.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode = Breakpoints.of(context);
    final gutter = gutterFor(mode);
    final compact = mode.isCompact;
    final playlists = ref.watch(playlistsProvider);

    // Surface the outcome of add/refresh/delete as a snackbar.
    ref.listen(playlistManagerProvider, (previous, next) {
      final messenger = ScaffoldMessenger.maybeOf(context);
      if (messenger == null) return;
      switch (next) {
        case PlaylistActionSuccess(:final message):
          messenger.showSnackBar(
            SnackBar(
              content: Text(message),
              behavior: SnackBarBehavior.floating,
            ),
          );
        case PlaylistActionError(:final message):
          messenger.showSnackBar(
            SnackBar(
              content: Text(message),
              backgroundColor: const Color(0xFF3A1512),
              behavior: SnackBarBehavior.floating,
              duration: const Duration(seconds: 6),
            ),
          );
        case PlaylistActionIdle() || PlaylistActionBusy():
          break;
      }
    });

    return ListView(
      padding: EdgeInsets.fromLTRB(
        gutter,
        compact ? MediaQuery.paddingOf(context).top + 18 : 26,
        gutter,
        40,
      ),
      children: [
        Text(
          'Ajustes',
          style: AppType.display(size: 30, letterSpacingEm: -0.032),
        ),
        const SizedBox(height: 6),
        MonoLabel('Listas, biblioteca y reproducción', size: 10),

        const SizedBox(height: 30),
        Row(
          children: [
            Expanded(child: SectionHeader(title: 'Mis listas', titleSize: 17)),
            AmberButton(
              label: 'Añadir lista',
              icon: Icons.add_rounded,
              compact: true,
              onPressed: () => showAddPlaylistDialog(context),
            ),
          ],
        ),
        const SizedBox(height: 16),

        playlists.when(
          loading: () => const Padding(
            padding: EdgeInsets.symmetric(vertical: 40),
            child: Center(
              child: CircularProgressIndicator(color: AppColors.cyan),
            ),
          ),
          error: (error, _) => _Message(text: 'No se pudieron cargar: $error'),
          data: (items) {
            if (items.isEmpty) {
              return const _Message(
                text: 'Todavía no has añadido ninguna lista M3U.',
              );
            }
            return Column(
              children: [
                for (final playlist in items)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: _PlaylistCard(playlist: playlist),
                  ),
              ],
            );
          },
        ),

        const SizedBox(height: 34),
        SectionHeader(title: 'Idioma y reproducción', titleSize: 17),
        const SizedBox(height: 16),
        const PreferencesPanel(),

        const SizedBox(height: 34),
        SectionHeader(title: 'Biblioteca', titleSize: 17),
        const SizedBox(height: 16),
        PanelSurface(
          padding: const EdgeInsets.all(6),
          child: Column(
            children: [
              _ActionTile(
                icon: Icons.history_rounded,
                title: 'Borrar el historial de reproducción',
                subtitle:
                    'Vacía «Continuar viendo» y reinicia las recomendaciones.',
                onTap: () async {
                  final confirmed = await _confirm(
                    context,
                    title: 'Borrar el historial',
                    message:
                        'Se perderán todas las posiciones guardadas. '
                        'Las listas y sus contenidos no se tocan.',
                    confirmLabel: 'Borrar',
                  );
                  if (confirmed) {
                    await ref.read(progressRepositoryProvider).clearAll();
                  }
                },
              ),
            ],
          ),
        ),

        const SizedBox(height: 34),
        SectionHeader(title: 'Atajos de teclado', titleSize: 17),
        const SizedBox(height: 16),
        const _ShortcutsPanel(),
      ],
    );
  }
}

class _PlaylistCard extends ConsumerWidget {
  const _PlaylistCard({required this.playlist});

  final PlaylistEntity playlist;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final busy = ref.watch(playlistManagerProvider) is PlaylistActionBusy;
    final manager = ref.read(playlistManagerProvider.notifier);

    return PanelSurface(
      padding: const EdgeInsets.fromLTRB(20, 18, 14, 18),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _SourceIcon(type: playlist.sourceType),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  playlist.name,
                  style: AppType.body(
                    size: 15.5,
                    weight: FontWeight.w600,
                    height: 1.25,
                  ),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 14,
                  runSpacing: 4,
                  children: [
                    _Stat(label: 'Canales', value: playlist.channelCount),
                    _Stat(label: 'Películas', value: playlist.movieCount),
                    _Stat(label: 'Series', value: playlist.seriesCount),
                  ],
                ),
                const SizedBox(height: 8),
                MonoLabel(
                  'Actualizada ${formatRelative(playlist.updatedAt)}',
                  size: 9.5,
                  color: Colors.white.withValues(alpha: 0.34),
                ),
                if (playlist.source.isNotEmpty) ...[
                  const SizedBox(height: 5),
                  Text(
                    playlist.source,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppType.body(
                      size: 11.5,
                      height: 1.2,
                      color: Colors.white.withValues(alpha: 0.28),
                    ),
                  ),
                ],
                if (playlist.lastError != null) ...[
                  const SizedBox(height: 10),
                  _ErrorNote(message: playlist.lastError!),
                ],
              ],
            ),
          ),
          const SizedBox(width: 10),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (playlist.canRefresh)
                IconButton(
                  onPressed: busy ? null : () => manager.refresh(playlist.id),
                  icon: const Icon(Icons.refresh_rounded),
                  iconSize: 19,
                  color: Colors.white.withValues(alpha: 0.6),
                  tooltip: 'Actualizar ahora',
                ),
              IconButton(
                onPressed: busy ? null : () => _rename(context, ref, playlist),
                icon: const Icon(Icons.edit_outlined),
                iconSize: 18,
                color: Colors.white.withValues(alpha: 0.5),
                tooltip: 'Renombrar',
              ),
              IconButton(
                onPressed: busy
                    ? null
                    : () async {
                        final confirmed = await _confirm(
                          context,
                          title: 'Eliminar «${playlist.name}»',
                          message:
                              'Se borrarán sus ${playlist.totalItems} elementos '
                              'y su historial. Esta acción no se puede deshacer.',
                          confirmLabel: 'Eliminar',
                          destructive: true,
                        );
                        if (confirmed) await manager.delete(playlist.id);
                      },
                icon: const Icon(Icons.delete_outline_rounded),
                iconSize: 19,
                color: Colors.white.withValues(alpha: 0.5),
                tooltip: 'Eliminar',
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _rename(
    BuildContext context,
    WidgetRef ref,
    PlaylistEntity playlist,
  ) async {
    final controller = TextEditingController(text: playlist.name);
    final name = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF14141A),
        title: const Text('Renombrar lista'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(labelText: 'Nombre'),
          onSubmitted: (value) => Navigator.of(context).pop(value),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(controller.text),
            child: const Text('Guardar'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (name != null && name.trim().isNotEmpty) {
      await ref
          .read(playlistManagerProvider.notifier)
          .rename(playlist.id, name);
    }
  }
}

class _SourceIcon extends StatelessWidget {
  const _SourceIcon({required this.type});

  final PlaylistSourceType type;

  @override
  Widget build(BuildContext context) => Container(
    width: 40,
    height: 40,
    decoration: BoxDecoration(
      gradient: AppColors.amberGradient,
      borderRadius: BorderRadius.circular(12),
      boxShadow: [
        BoxShadow(
          color: AppColors.amberGlow(0.3),
          blurRadius: 18,
          offset: const Offset(0, 6),
        ),
      ],
    ),
    child: Icon(
      switch (type) {
        PlaylistSourceType.url => Icons.cloud_outlined,
        PlaylistSourceType.file => Icons.insert_drive_file_outlined,
        PlaylistSourceType.text => Icons.notes_rounded,
      },
      size: 19,
      color: AppColors.onAmber,
    ),
  );
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value});

  final String label;
  final int value;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(
        '$value',
        style: AppType.mono(
          size: 12,
          letterSpacingEm: 0.02,
          color: AppColors.cyan.withValues(alpha: 0.85),
        ),
      ),
      const SizedBox(width: 5),
      Text(
        label,
        style: AppType.body(
          size: 12,
          height: 1.2,
          color: Colors.white.withValues(alpha: 0.42),
        ),
      ),
    ],
  );
}

class _ErrorNote extends StatelessWidget {
  const _ErrorNote({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
    decoration: BoxDecoration(
      color: AppColors.amberDeep.withValues(alpha: 0.1),
      borderRadius: BorderRadius.circular(10),
      border: Border.all(color: AppColors.amberDeep.withValues(alpha: 0.3)),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(
          Icons.warning_amber_rounded,
          size: 15,
          color: AppColors.amberLight,
        ),
        const SizedBox(width: 9),
        Expanded(
          child: Text(
            message,
            style: AppType.body(
              size: 12,
              height: 1.4,
              color: Colors.white.withValues(alpha: 0.72),
            ),
          ),
        ),
      ],
    ),
  );
}

class _ActionTile extends StatefulWidget {
  const _ActionTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  State<_ActionTile> createState() => _ActionTileState();
}

class _ActionTileState extends State<_ActionTile> {
  // Already a focus stop via `InkWell` below — this only observes it to
  // drive the ring, the same pattern as `AmberButton`.
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final icon = widget.icon;
    final title = widget.title;
    final subtitle = widget.subtitle;

    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onFocusChange: (value) {
        if (value != _focused) setState(() => _focused = value);
      },
      child: FocusRing(
        visible: _focused,
        radius: AppRadius.panelSmall,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: widget.onTap,
            borderRadius: BorderRadius.circular(14),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
              child: Row(
                children: [
                  Icon(
                    icon,
                    size: 20,
                    color: Colors.white.withValues(alpha: 0.6),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          title,
                          style: AppType.body(
                            size: 14.5,
                            weight: FontWeight.w500,
                            height: 1.25,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          subtitle,
                          style: AppType.body(
                            size: 12.5,
                            height: 1.35,
                            color: Colors.white.withValues(alpha: 0.42),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    Icons.chevron_right_rounded,
                    color: Colors.white.withValues(alpha: 0.3),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ShortcutsPanel extends StatelessWidget {
  const _ShortcutsPanel();

  static const _shortcuts = [
    ('Espacio', 'Reproducir / pausar'),
    ('← / →', 'Retroceder / avanzar 10 s'),
    ('↑ / ↓', 'Subir / bajar volumen'),
    ('F', 'Pantalla completa'),
    ('M', 'Silenciar'),
    ('Esc', 'Salir del reproductor'),
  ];

  @override
  Widget build(BuildContext context) => PanelSurface(
    padding: const EdgeInsets.all(20),
    child: Column(
      children: [
        for (final (key, description) in _shortcuts)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(
              children: [
                Container(
                  constraints: const BoxConstraints(minWidth: 74),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.06),
                    borderRadius: BorderRadius.circular(7),
                    border: Border.all(color: AppColors.borderSubtle),
                  ),
                  child: Text(
                    key,
                    textAlign: TextAlign.center,
                    style: AppType.mono(
                      size: 11,
                      color: Colors.white.withValues(alpha: 0.75),
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Text(
                  description,
                  style: AppType.body(
                    size: 13,
                    height: 1.2,
                    color: Colors.white.withValues(alpha: 0.55),
                  ),
                ),
              ],
            ),
          ),
      ],
    ),
  );
}

class _Message extends StatelessWidget {
  const _Message({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) => PanelSurface(
    padding: const EdgeInsets.all(28),
    child: Center(
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: AppType.body(color: AppColors.foregroundMuted),
      ),
    ),
  );
}

/// Shared confirmation dialog for destructive actions.
Future<bool> _confirm(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  bool destructive = false,
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      backgroundColor: const Color(0xFF14141A),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: AppColors.borderStrong),
      ),
      title: Text(title, style: AppType.display(size: 20)),
      content: Text(
        message,
        style: AppType.body(size: 14, color: AppColors.foregroundMuted),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Cancelar'),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(true),
          style: TextButton.styleFrom(
            foregroundColor: destructive
                ? const Color(0xFFFF7A6B)
                : AppColors.cyan,
          ),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  return result ?? false;
}
