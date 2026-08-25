import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/app_buttons.dart';
import '../../../../core/widgets/focus_ring.dart';
import '../../../../core/widgets/focusable.dart';
import '../../../../domain/entities/media_language.dart';
import '../../../providers/settings_providers.dart';

/// Language and playback preferences.
///
/// The content language is the important one: it does not hide anything, it
/// promotes. On a 15 000-channel provider list, putting the user's language
/// first is the difference between a usable app and endless scrolling.
class PreferencesPanel extends ConsumerWidget {
  const PreferencesPanel({super.key});

  /// The languages worth offering; the classifier can produce these.
  static const _offered = [
    MediaLanguage.spanish,
    MediaLanguage.english,
    MediaLanguage.french,
    MediaLanguage.portuguese,
    MediaLanguage.italian,
    MediaLanguage.german,
    MediaLanguage.arabic,
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final notifier = ref.read(settingsProvider.notifier);

    return PanelSurface(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _Label(
            title: 'Idioma preferido del contenido',
            subtitle:
                'Canales, películas y series en este idioma aparecen primero '
                'en el inicio y en todas las listas. No se oculta nada.',
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 9,
            runSpacing: 9,
            children: [
              FilterPill(
                label: 'Sin preferencia',
                selected: settings.preferredContentLanguage == null,
                onTap: () => notifier.setPreferredContentLanguage(null),
              ),
              for (final language in _offered)
                FilterPill(
                  label: language.label,
                  selected: settings.preferredContentLanguage == language,
                  onTap: () => notifier.setPreferredContentLanguage(
                    settings.preferredContentLanguage == language
                        ? null
                        : language,
                  ),
                ),
            ],
          ),

          const _Divider(),

          _Label(
            title: 'Audio preferido',
            subtitle:
                'Si un título ofrece varias pistas de audio, se elige esta '
                'automáticamente al empezar.',
          ),
          const SizedBox(height: 14),
          _LanguageRow(
            selected: settings.preferredAudioLanguage,
            onSelect: notifier.setPreferredAudioLanguage,
            noneLabel: 'La del stream',
          ),

          const _Divider(),

          _Label(
            title: 'Subtítulos',
            subtitle:
                'Actívalos para que se seleccionen solos cuando el título '
                'los incluya.',
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              _Toggle(
                value: settings.subtitlesEnabled,
                onChanged: (value) =>
                    notifier.setSubtitlesEnabled(enabled: value),
              ),
              const SizedBox(width: 12),
              Text(
                settings.subtitlesEnabled
                    ? 'Activados por defecto'
                    : 'Desactivados por defecto',
                style: AppType.body(size: 13, color: AppColors.foregroundMuted),
              ),
            ],
          ),
          if (settings.subtitlesEnabled) ...[
            const SizedBox(height: 14),
            _LanguageRow(
              selected: settings.preferredSubtitleLanguage,
              onSelect: notifier.setPreferredSubtitleLanguage,
              noneLabel: 'Cualquiera',
            ),
          ],

          const _Divider(),

          Row(
            children: [
              _Toggle(
                value: settings.autoPlayNextEpisode,
                onChanged: (value) =>
                    notifier.setAutoPlayNextEpisode(enabled: value),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _Label(
                  title: 'Reproducir el siguiente capítulo',
                  subtitle:
                      'Al terminar un episodio, encadena con el siguiente de '
                      'la temporada.',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _LanguageRow extends StatelessWidget {
  const _LanguageRow({
    required this.selected,
    required this.onSelect,
    required this.noneLabel,
  });

  final MediaLanguage? selected;
  final void Function(MediaLanguage?) onSelect;
  final String noneLabel;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: [
      LanguagePill(
        label: noneLabel.toUpperCase(),
        selected: selected == null,
        onTap: () => onSelect(null),
      ),
      for (final language in PreferencesPanel._offered)
        LanguagePill(
          label: language.code,
          selected: selected == language,
          onTap: () => onSelect(selected == language ? null : language),
        ),
    ],
  );
}

class _Label extends StatelessWidget {
  const _Label({required this.title, required this.subtitle});

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(
        title,
        style: AppType.body(size: 15, weight: FontWeight.w600, height: 1.25),
      ),
      const SizedBox(height: 5),
      Text(
        subtitle,
        style: AppType.body(size: 12.5, color: AppColors.foregroundFaint),
      ),
    ],
  );
}

class _Divider extends StatelessWidget {
  const _Divider();

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 20),
    child: Container(height: 1, color: AppColors.borderFaint),
  );
}

/// A small amber switch matching the design's accent.
class _Toggle extends StatelessWidget {
  const _Toggle({required this.value, required this.onChanged});

  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => Focusable(
    onTap: () => onChanged(!value),
    builder: (context, state) => Semantics(
      toggled: value,
      child: FocusRing(
        visible: state.focused,
        radius: AppRadius.pill,
        child: AnimatedContainer(
          duration: AppMotion.fast,
          width: 44,
          height: 26,
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            gradient: value ? AppColors.amberGradient : null,
            color: value ? null : Colors.white.withValues(alpha: 0.08),
            borderRadius: const BorderRadius.all(AppRadius.pill),
            border: Border.all(
              color: value
                  ? AppColors.amberLight.withValues(alpha: 0.5)
                  : AppColors.borderSubtle,
            ),
          ),
          child: AnimatedAlign(
            duration: AppMotion.fast,
            curve: AppMotion.spatial,
            alignment: value ? Alignment.centerRight : Alignment.centerLeft,
            child: Container(
              width: 20,
              height: 20,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: value ? AppColors.onAmber : Colors.white,
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
