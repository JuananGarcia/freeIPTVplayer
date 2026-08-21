import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/responsive.dart';
import '../../../core/widgets/app_buttons.dart';
import '../../../domain/entities/channel_entity.dart';
import '../../../domain/entities/media_category.dart';
import '../../../domain/entities/media_language.dart';
import '../../../domain/entities/playable_media.dart';
import '../../providers/channel_providers.dart';
import '../../providers/repository_providers.dart';
import '../home/home_view_model.dart';
import 'widgets/channel_row.dart';

/// "Canales": category pills, language pills, and the grouped channel table.
///
/// When no category is selected the list is rendered grouped — category
/// header, then a language band inside it — which is the "categoría, y dentro
/// de cada categoría por idioma" hierarchy. Selecting a category collapses
/// that into a flat table for that category.
class ChannelsScreen extends ConsumerWidget {
  const ChannelsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode = Breakpoints.of(context);
    final gutter = gutterFor(mode);
    final compact = mode.isCompact;

    final filter = ref.watch(channelFilterProvider);
    final grouped = ref.watch(groupedChannelsProvider);
    final total = ref.watch(channelResultCountProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(
            gutter,
            compact ? MediaQuery.paddingOf(context).top + 18 : 26,
            gutter,
            0,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                'Canales',
                style: AppType.display(size: 30, letterSpacingEm: -0.032),
              ),
              const SizedBox(width: 14),
              MonoLabel('$total resultados', size: 11),
            ],
          ),
        ),

        const SizedBox(height: 22),
        _CategoryPills(gutter: gutter),

        const SizedBox(height: 16),
        _LanguagePills(gutter: gutter),

        const SizedBox(height: 24),
        Expanded(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              compact ? 16 : gutter,
              0,
              compact ? 16 : gutter,
              compact ? 0 : gutter,
            ),
            child: grouped.when(
              loading: () => const Center(
                child: CircularProgressIndicator(color: AppColors.cyan),
              ),
              error: (error, _) => _ChannelsError(message: '$error'),
              data: (groups) {
                if (groups.isEmpty) {
                  return _NoResults(
                    hasFilters:
                        filter.category != null ||
                        filter.language != null ||
                        filter.search.isNotEmpty ||
                        filter.favoritesOnly,
                    onClear: () =>
                        ref.read(channelFilterProvider.notifier).clear(),
                  );
                }
                return PanelSurface(
                  child: _ChannelList(
                    groups: groups,
                    compact: compact,
                    // Category headers are redundant once one is selected.
                    showCategoryHeaders: filter.category == null,
                    showLanguageHeaders: filter.language == null,
                  ),
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}

class _CategoryPills extends ConsumerWidget {
  const _CategoryPills({required this.gutter});

  final double gutter;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final counts = ref.watch(categoryCountsProvider).valueOrNull ?? const {};
    final selected = ref.watch(channelFilterProvider).category;
    final notifier = ref.read(channelFilterProvider.notifier);

    return SizedBox(
      height: 42,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: EdgeInsets.symmetric(horizontal: gutter),
        clipBehavior: Clip.none,
        children: [
          FilterPill(
            label: 'Todos',
            selected: selected == null,
            onTap: () => notifier.toggleCategory(null),
          ),
          for (final MapEntry(key: category, value: count) in counts.entries)
            Padding(
              padding: const EdgeInsets.only(left: 9),
              child: FilterPill(
                label: category.label,
                count: count,
                selected: selected == category,
                onTap: () => notifier.toggleCategory(category),
              ),
            ),
        ],
      ),
    );
  }
}

class _LanguagePills extends ConsumerWidget {
  const _LanguagePills({required this.gutter});

  final double gutter;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final counts = ref.watch(languageCountsProvider).valueOrNull ?? const {};
    if (counts.isEmpty) return const SizedBox.shrink();

    final selected = ref.watch(channelFilterProvider).language;
    final notifier = ref.read(channelFilterProvider.notifier);

    return SizedBox(
      height: 30,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: EdgeInsets.symmetric(horizontal: gutter),
        children: [
          Padding(
            padding: const EdgeInsets.only(right: 10, top: 6),
            child: MonoLabel('Idioma', size: 10, letterSpacingEm: 0.2),
          ),
          LanguagePill(
            label: 'TODOS',
            selected: selected == null,
            onTap: () => notifier.toggleLanguage(null),
          ),
          for (final MapEntry(key: language, value: count) in counts.entries)
            Padding(
              padding: const EdgeInsets.only(left: 8),
              child: LanguagePill(
                label: '${language.code} · $count',
                selected: selected == language,
                onTap: () => notifier.toggleLanguage(language),
              ),
            ),
        ],
      ),
    );
  }
}

/// The grouped, virtualised channel list.
///
/// A provider list can hold 100k channels, so this builds lazily off a
/// flattened index rather than materialising nested `Column`s.
class _ChannelList extends ConsumerWidget {
  const _ChannelList({
    required this.groups,
    required this.compact,
    required this.showCategoryHeaders,
    required this.showLanguageHeaders,
  });

  final List<CategoryGroup> groups;
  final bool compact;
  final bool showCategoryHeaders;
  final bool showLanguageHeaders;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rows = _flatten();

    return Column(
      children: [
        if (!compact) const _TableHeader(),
        Expanded(
          child: ListView.builder(
            padding: EdgeInsets.zero,
            itemCount: rows.length,
            itemExtentBuilder: (index, _) => switch (rows[index]) {
              _CategoryHeaderRow() => 46,
              _LanguageHeaderRow() => 34,
              _ChannelDataRow() => compact ? 64 : 62,
            },
            itemBuilder: (context, index) => switch (rows[index]) {
              final _CategoryHeaderRow row => _CategoryHeader(
                category: row.category,
                count: row.count,
              ),
              final _LanguageHeaderRow row => _LanguageHeader(
                language: row.language,
                count: row.count,
              ),
              final _ChannelDataRow row => ChannelListRow(
                channel: row.channel,
                compact: compact,
                onPlay: () =>
                    ref.play(PlayableMedia.fromChannel(row.channel)),
                onToggleFavorite: () => ref
                    .read(channelRepositoryProvider)
                    .setFavorite(
                      row.channel.id,
                      isFavorite: !row.channel.isFavorite,
                    ),
              ),
            },
          ),
        ),
      ],
    );
  }

  List<_Row> _flatten() {
    final rows = <_Row>[];
    for (final group in groups) {
      if (showCategoryHeaders) {
        rows.add(
          _CategoryHeaderRow(
            category: group.category,
            count: group.channelCount,
          ),
        );
      }
      for (final languageGroup in group.languageGroups) {
        if (showLanguageHeaders && group.languageGroups.length > 1) {
          rows.add(
            _LanguageHeaderRow(
              language: languageGroup.language,
              count: languageGroup.channels.length,
            ),
          );
        }
        for (final channel in languageGroup.channels) {
          rows.add(_ChannelDataRow(channel));
        }
      }
    }
    return rows;
  }
}

sealed class _Row {
  const _Row();
}

class _CategoryHeaderRow extends _Row {
  const _CategoryHeaderRow({required this.category, required this.count});

  final MediaCategory category;
  final int count;
}

class _LanguageHeaderRow extends _Row {
  const _LanguageHeaderRow({required this.language, required this.count});

  final MediaLanguage language;
  final int count;
}

class _ChannelDataRow extends _Row {
  const _ChannelDataRow(this.channel);

  final ChannelEntity channel;
}

class _TableHeader extends StatelessWidget {
  const _TableHeader();

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(20, 13, 20, 13),
    decoration: BoxDecoration(
      border: Border(
        bottom: BorderSide(color: Colors.white.withValues(alpha: 0.07)),
      ),
    ),
    child: Row(
      children: [
        SizedBox(width: 56, child: MonoLabel('Logo', size: 10)),
        const SizedBox(width: 16),
        Expanded(flex: 16, child: MonoLabel('Nombre', size: 10)),
        const SizedBox(width: 16),
        Expanded(flex: 10, child: MonoLabel('Grupo', size: 10)),
        const SizedBox(width: 16),
        SizedBox(width: 120, child: MonoLabel('Calidad', size: 10)),
        const SizedBox(width: 84),
      ],
    ),
  );
}

class _CategoryHeader extends StatelessWidget {
  const _CategoryHeader({required this.category, required this.count});

  final MediaCategory category;
  final int count;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
    alignment: Alignment.centerLeft,
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        Text(
          category.label,
          style: AppType.display(
            size: 17,
            weight: FontWeight.w600,
            letterSpacingEm: -0.015,
          ),
        ),
        const SizedBox(width: 10),
        MonoLabel('$count', size: 10),
      ],
    ),
  );
}

class _LanguageHeader extends StatelessWidget {
  const _LanguageHeader({required this.language, required this.count});

  final MediaLanguage language;
  final int count;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(20, 6, 20, 6),
    alignment: Alignment.centerLeft,
    child: Row(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(
            color: AppColors.cyan.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: AppColors.cyan.withValues(alpha: 0.25)),
          ),
          child: Text(
            language.code,
            style: AppType.mono(
              size: 9.5,
              letterSpacingEm: 0.12,
              color: AppColors.cyanBright,
            ),
          ),
        ),
        const SizedBox(width: 9),
        Text(
          language.label,
          style: AppType.body(
            size: 12,
            height: 1.2,
            color: AppColors.foregroundFaint,
          ),
        ),
        const SizedBox(width: 8),
        MonoLabel('$count', size: 9),
      ],
    ),
  );
}

class _NoResults extends StatelessWidget {
  const _NoResults({required this.hasFilters, required this.onClear});

  final bool hasFilters;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) => Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          Icons.filter_alt_off_rounded,
          size: 36,
          color: Colors.white.withValues(alpha: 0.2),
        ),
        const SizedBox(height: 16),
        Text(
          hasFilters
              ? 'Ningún canal coincide con estos filtros'
              : 'Esta lista no tiene canales en directo',
          style: AppType.body(color: AppColors.foregroundMuted),
        ),
        if (hasFilters) ...[
          const SizedBox(height: 18),
          GhostButton(label: 'Quitar filtros', onPressed: onClear),
        ],
      ],
    ),
  );
}

class _ChannelsError extends StatelessWidget {
  const _ChannelsError({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(30),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.error_outline_rounded,
            size: 34,
            color: AppColors.amberDeep,
          ),
          const SizedBox(height: 14),
          Text(
            'No se pudieron cargar los canales',
            style: AppType.body(size: 15, weight: FontWeight.w500),
          ),
          const SizedBox(height: 8),
          Text(
            message,
            textAlign: TextAlign.center,
            style: AppType.body(size: 13, color: AppColors.foregroundFaint),
          ),
        ],
      ),
    ),
  );
}
