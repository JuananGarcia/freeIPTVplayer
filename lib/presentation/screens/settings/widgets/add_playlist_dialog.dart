import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/glass_surface.dart';
import '../../../../core/widgets/app_buttons.dart';
import '../../../../core/widgets/focus_ring.dart';
import '../../../../domain/entities/playlist_entity.dart';
import '../../../../domain/repositories/playlist_repository.dart';
import '../../../providers/playlist_providers.dart';

/// Opens the "add a list" flow.
Future<void> showAddPlaylistDialog(BuildContext context) => showDialog<void>(
  context: context,
  barrierColor: Colors.black.withValues(alpha: 0.7),
  builder: (context) => const AddPlaylistDialog(),
);

/// Three ways in: a remote URL, a file on disk, or pasted text.
///
/// The three share one name field and one submit path so that whichever
/// source the user picks, the resulting playlist is indistinguishable.
///
/// Shown via `showDialog` (see [showAddPlaylistDialog]), which — like any
/// `ModalRoute` — installs its own `FocusScope`, so no explicit one is
/// needed here to keep the D-pad from escaping to Ajustes behind it.
class AddPlaylistDialog extends ConsumerStatefulWidget {
  const AddPlaylistDialog({super.key});

  @override
  ConsumerState<AddPlaylistDialog> createState() => _AddPlaylistDialogState();
}

class _AddPlaylistDialogState extends ConsumerState<AddPlaylistDialog> {
  final _nameController = TextEditingController();
  final _urlController = TextEditingController();
  final _textController = TextEditingController();

  PlaylistSourceType _sourceType = PlaylistSourceType.url;
  String? _filePath;
  String? _fileName;
  String? _validationError;

  @override
  void dispose() {
    _nameController.dispose();
    _urlController.dispose();
    _textController.dispose();
    super.dispose();
  }

  Future<void> _pickFile() async {
    // `FileType.any` rather than a custom extension filter: on Android the
    // SAF picker maps extensions to MIME types, and `.m3u` has no registered
    // type there, so a filter would grey out the very files we want.
    final picked = await FilePicker.pickFile(type: FileType.any);
    final path = picked?.path;
    if (path == null) return;

    setState(() {
      _filePath = path;
      _fileName = picked!.name;
      _validationError = null;
      if (_nameController.text.trim().isEmpty) {
        _nameController.text = _fileName!.replaceAll(
          RegExp(r'\.(m3u8?|txt)$', caseSensitive: false),
          '',
        );
      }
    });
  }

  PlaylistDraft? _buildDraft() {
    var name = _nameController.text.trim();

    switch (_sourceType) {
      case PlaylistSourceType.url:
        final url = _urlController.text.trim();
        if (url.isEmpty) {
          setState(
            () => _validationError = 'Escribe la dirección de la lista.',
          );
          return null;
        }
        if (name.isEmpty) name = _nameFromUrl(url);
        return PlaylistDraft.url(name: name, url: url);

      case PlaylistSourceType.file:
        final path = _filePath;
        if (path == null) {
          setState(() => _validationError = 'Selecciona un archivo .m3u.');
          return null;
        }
        if (name.isEmpty) name = _fileName ?? 'Lista local';
        return PlaylistDraft.file(name: name, path: path);

      case PlaylistSourceType.text:
        final content = _textController.text.trim();
        if (content.isEmpty) {
          setState(() => _validationError = 'Pega el contenido de la lista.');
          return null;
        }
        if (name.isEmpty) name = 'Lista pegada';
        return PlaylistDraft.text(name: name, content: content);
    }
  }

  Future<void> _submit() async {
    setState(() => _validationError = null);
    final draft = _buildDraft();
    if (draft == null) return;

    final playlist = await ref
        .read(playlistManagerProvider.notifier)
        .add(draft);

    // Only close on success: on failure the message stays visible next to the
    // input the user needs to fix.
    if (playlist != null && mounted) Navigator.of(context).pop();
  }

  static String _nameFromUrl(String url) {
    final host = Uri.tryParse(url)?.host;
    return host == null || host.isEmpty ? 'Lista remota' : host;
  }

  @override
  Widget build(BuildContext context) {
    final action = ref.watch(playlistManagerProvider);
    final busy = action is PlaylistActionBusy;
    final failureMessage = action is PlaylistActionError
        ? action.message
        : null;

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.all(24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: GlassSurface(
          radius: AppRadius.bar,
          fill: const Color(0xFF101014).withValues(alpha: 0.95),
          borderColor: AppColors.borderStrong,
          padding: const EdgeInsets.all(26),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Añadir lista M3U',
                        style: AppType.display(
                          size: 24,
                          letterSpacingEm: -0.03,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: busy
                          ? null
                          : () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close_rounded),
                      color: Colors.white.withValues(alpha: 0.5),
                      // First control in the dialog, so the D-pad has
                      // somewhere deterministic to land the moment it opens.
                      autofocus: true,
                    ),
                  ],
                ),
                const SizedBox(height: 18),

                Row(
                  children: [
                    for (final type in PlaylistSourceType.values)
                      Padding(
                        padding: const EdgeInsets.only(right: 9),
                        child: FilterPill(
                          label: switch (type) {
                            PlaylistSourceType.url => 'Desde URL',
                            PlaylistSourceType.file => 'Desde archivo',
                            PlaylistSourceType.text => 'Pegar texto',
                          },
                          selected: _sourceType == type,
                          onTap: busy
                              ? () {}
                              : () => setState(() {
                                  _sourceType = type;
                                  _validationError = null;
                                }),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 22),

                _Field(
                  label: 'Nombre',
                  hint: 'Opcional — se genera solo si lo dejas vacío',
                  controller: _nameController,
                  enabled: !busy,
                ),
                const SizedBox(height: 16),

                switch (_sourceType) {
                  PlaylistSourceType.url => _Field(
                    label: 'Dirección',
                    hint: 'https://ejemplo.com/lista.m3u',
                    controller: _urlController,
                    enabled: !busy,
                    keyboardType: TextInputType.url,
                    onSubmitted: (_) => _submit(),
                  ),
                  PlaylistSourceType.file => _FilePickerField(
                    fileName: _fileName,
                    enabled: !busy,
                    onPick: _pickFile,
                  ),
                  PlaylistSourceType.text => _Field(
                    label: 'Contenido',
                    hint: '#EXTM3U\n#EXTINF:-1 tvg-id="…",Canal\nhttp://…',
                    controller: _textController,
                    enabled: !busy,
                    maxLines: 7,
                  ),
                },

                if (_validationError != null || failureMessage != null) ...[
                  const SizedBox(height: 16),
                  _InlineError(message: _validationError ?? failureMessage!),
                ],

                const SizedBox(height: 24),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    if (busy) ...[
                      const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: AppColors.cyan,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Text(
                        action.message,
                        style: AppType.body(
                          size: 13,
                          color: AppColors.foregroundMuted,
                        ),
                      ),
                      const Spacer(),
                    ],
                    GhostButton(
                      label: 'Cancelar',
                      onPressed: busy
                          ? null
                          : () => Navigator.of(context).pop(),
                    ),
                    const SizedBox(width: 10),
                    AmberButton(
                      label: 'Añadir',
                      icon: Icons.add_rounded,
                      onPressed: busy ? null : _submit,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Field extends StatelessWidget {
  const _Field({
    required this.label,
    required this.hint,
    required this.controller,
    this.enabled = true,
    this.maxLines = 1,
    this.keyboardType,
    this.onSubmitted,
  });

  final String label;
  final String hint;
  final TextEditingController controller;
  final bool enabled;
  final int maxLines;
  final TextInputType? keyboardType;
  final ValueChanged<String>? onSubmitted;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      MonoLabel(label, size: 10, letterSpacingEm: 0.18),
      const SizedBox(height: 8),
      TextField(
        controller: controller,
        enabled: enabled,
        maxLines: maxLines,
        keyboardType: keyboardType,
        onSubmitted: onSubmitted,
        style: AppType.body(size: 14, height: 1.4),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: AppType.body(
            size: 13.5,
            height: 1.4,
            color: Colors.white.withValues(alpha: 0.28),
          ),
          filled: true,
          fillColor: Colors.white.withValues(alpha: 0.045),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 13,
          ),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(13),
            borderSide: BorderSide(color: AppColors.borderSubtle),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(13),
            borderSide: BorderSide(color: AppColors.borderSubtle),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(13),
            borderSide: BorderSide(
              color: AppColors.cyan.withValues(alpha: 0.5),
            ),
          ),
        ),
      ),
    ],
  );
}

class _FilePickerField extends StatefulWidget {
  const _FilePickerField({
    required this.fileName,
    required this.enabled,
    required this.onPick,
  });

  final String? fileName;
  final bool enabled;
  final VoidCallback onPick;

  @override
  State<_FilePickerField> createState() => _FilePickerFieldState();
}

class _FilePickerFieldState extends State<_FilePickerField> {
  // Already a focus stop via `InkWell` below — this only observes it to
  // drive the ring, the same pattern as `AmberButton`.
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final fileName = widget.fileName;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        MonoLabel('Archivo', size: 10, letterSpacingEm: 0.18),
        const SizedBox(height: 8),
        Focus(
          canRequestFocus: false,
          skipTraversal: true,
          onFocusChange: (value) {
            if (value != _focused) setState(() => _focused = value);
          },
          child: FocusRing(
            visible: _focused,
            radius: AppRadius.control,
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: widget.enabled ? widget.onPick : null,
                borderRadius: BorderRadius.circular(13),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 18,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.045),
                    borderRadius: BorderRadius.circular(13),
                    border: Border.all(
                      color: fileName == null
                          ? AppColors.borderSubtle
                          : AppColors.cyan.withValues(alpha: 0.4),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        fileName == null
                            ? Icons.upload_file_rounded
                            : Icons.check_circle_outline_rounded,
                        size: 20,
                        color: fileName == null
                            ? Colors.white.withValues(alpha: 0.45)
                            : AppColors.cyan,
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Text(
                          fileName ?? 'Selecciona un archivo .m3u o .m3u8',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppType.body(
                            size: 13.5,
                            height: 1.3,
                            color: Colors.white.withValues(
                              alpha: fileName == null ? 0.45 : 0.85,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _InlineError extends StatelessWidget {
  const _InlineError({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    decoration: BoxDecoration(
      color: AppColors.amberDeep.withValues(alpha: 0.1),
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: AppColors.amberDeep.withValues(alpha: 0.35)),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(
          Icons.error_outline_rounded,
          size: 17,
          color: AppColors.amberLight,
        ),
        const SizedBox(width: 11),
        Expanded(
          child: Text(
            message,
            style: AppType.body(
              size: 13,
              height: 1.45,
              color: Colors.white.withValues(alpha: 0.8),
            ),
          ),
        ),
      ],
    ),
  );
}
