import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/app_buttons.dart';
import '../../../core/widgets/app_mark.dart';
import '../settings/widgets/add_playlist_dialog.dart';

/// First run: the app has no playlist, so there is nothing to browse.
///
/// Rather than showing four empty sections, the shell replaces itself with
/// this single call to action.
class OnboardingScreen extends ConsumerWidget {
  const OnboardingScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(40),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            const AppMark(size: 72),
            const SizedBox(height: 30),
            MonoLabel('Spatial IPTV · Interface System v1', size: 11),
            const SizedBox(height: 18),
            Text(
              'Free IPTV Player',
              textAlign: TextAlign.center,
              style: AppType.display(size: 40, height: 1.02),
            ),
            const SizedBox(height: 18),
            Text(
              'Añade tu primera lista M3U para empezar. Puedes usar una '
              'dirección remota, un archivo del dispositivo o pegar el '
              'contenido directamente.',
              textAlign: TextAlign.center,
              style: AppType.body(
                size: 16,
                color: AppColors.foregroundMuted,
              ),
            ),
            const SizedBox(height: 34),
            AmberButton(
              label: 'Añadir lista M3U',
              icon: Icons.add_rounded,
              onPressed: () => showAddPlaylistDialog(context),
            ),
            const SizedBox(height: 40),
            const _Capabilities(),
          ],
        ),
      ),
    ),
  );
}

class _Capabilities extends StatelessWidget {
  const _Capabilities();

  static const _items = [
    (
      Icons.translate_rounded,
      'Clasificación automática',
      'Los canales se agrupan por categoría y, dentro de cada una, por idioma.',
    ),
    (
      Icons.movie_outlined,
      'Películas y series',
      'El VOD se separa en su propia biblioteca, con temporadas y capítulos.',
    ),
    (
      Icons.play_circle_outline_rounded,
      'Continuar viendo',
      'Cada reproducción guarda su posición y se retoma donde la dejaste.',
    ),
  ];

  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (final (icon, title, description) in _items)
        Padding(
          padding: const EdgeInsets.only(bottom: 20),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, size: 19, color: AppColors.cyan.withValues(alpha: 0.75)),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: AppType.body(
                        size: 14,
                        weight: FontWeight.w600,
                        height: 1.3,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      description,
                      style: AppType.body(
                        size: 13,
                        height: 1.45,
                        color: Colors.white.withValues(alpha: 0.45),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
    ],
  );
}
