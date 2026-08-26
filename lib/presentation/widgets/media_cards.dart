import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_typography.dart';
import '../../core/widgets/artwork.dart';
import '../../core/widgets/focusable.dart';
import '../../core/widgets/focus_ring.dart';
import '../../core/widgets/hover_scale.dart';
import '../../core/widgets/progress_bar.dart';
import '../../core/widgets/app_buttons.dart';
import '../../domain/entities/movie_entity.dart';
import '../../domain/entities/progress_entity.dart';
import '../../domain/entities/series_entity.dart';

/// The 2:3 poster tile used in every VOD carousel.
class PosterCard extends StatefulWidget {
  const PosterCard({
    required this.title,
    required this.meta,
    required this.artworkUrl,
    required this.onTap,
    this.badge,
    this.width = 186,
    super.key,
  });

  PosterCard.movie(MovieEntity movie, {required this.onTap, this.width = 186, super.key})
    : title = movie.title,
      meta = movie.metaLine.isEmpty ? '—' : movie.metaLine,
      artworkUrl = movie.posterUrl,
      badge = movie.year?.toString();

  PosterCard.series(SeriesEntity series, {required this.onTap, this.width = 186, super.key})
    : title = series.title,
      meta = series.metaLine.isEmpty ? 'Serie' : series.metaLine,
      artworkUrl = series.posterUrl,
      badge = series.seasonCount > 0 ? 'T${series.seasonCount}' : null;

  final String title;
  final String meta;
  final String? artworkUrl;
  final String? badge;
  final VoidCallback onTap;
  final double width;

  /// The design's poster proportion (186 × 262).
  static const double posterRatio = 1.409;

  static const double _captionGap = 12;
  static const double _titleGap = 3;
  static const double _titleSize = 14;
  static const double _metaSize = 12;
  static const double _lineHeight = 1.2;

  /// Total height the card needs at [width], caption included.
  ///
  /// Carousels have to size their viewport up front, and getting this wrong
  /// clips the caption — so the measurement lives here, next to the layout it
  /// describes, and honours the user's text scale.
  static double heightFor(BuildContext context, double width) {
    final scaler = MediaQuery.textScalerOf(context);
    return width * posterRatio +
        _captionGap +
        scaler.scale(_titleSize) * _lineHeight +
        _titleGap +
        scaler.scale(_metaSize) * _lineHeight;
  }

  @override
  State<PosterCard> createState() => _PosterCardState();
}

class _PosterCardState extends State<PosterCard> {
  @override
  Widget build(BuildContext context) {
    // The design's posters are 186 × 262 — a 1:1.41 ratio.
    final posterHeight = widget.width * PosterCard.posterRatio;
    final glow = AppColors.tintFor(widget.title);

    return SizedBox(
      width: widget.width,
      child: Focusable(
        onTap: widget.onTap,
        builder: (context, state) {
          final active = state.active;
          return AnimatedSlide(
            offset: Offset(0, active ? -0.05 : 0),
            duration: AppMotion.slow,
            curve: AppMotion.spatial,
            child: AnimatedScale(
              scale: active ? 1.045 : 1.0,
              duration: AppMotion.slow,
              curve: AppMotion.spatial,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  AnimatedContainer(
                    duration: AppMotion.slow,
                    height: posterHeight,
                    decoration: BoxDecoration(
                      borderRadius: const BorderRadius.all(AppRadius.card),
                      border: Border.all(
                        color: active
                            ? Colors.white.withValues(alpha: 0.16)
                            : AppColors.borderSubtle,
                      ),
                      boxShadow: active
                          ? [
                              BoxShadow(
                                color: glow.withValues(alpha: 0.6),
                                blurRadius: 74,
                                offset: const Offset(0, 34),
                              ),
                            ]
                          : null,
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        Artwork(
                          url: widget.artworkUrl,
                          seed: widget.title,
                          decodeWidth: widget.width.round(),
                          placeholderLabel: '[ póster 2:3 ]',
                        ),
                        if (widget.badge != null)
                          Positioned(
                            right: 10,
                            top: 10,
                            child: _Badge(text: widget.badge!),
                          ),
                        // Play affordance on hover, as in the design's cards.
                        Positioned(
                          left: 0,
                          right: 0,
                          bottom: 0,
                          child: AnimatedOpacity(
                            opacity: active ? 1 : 0,
                            duration: AppMotion.fast,
                            child: Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.bottomCenter,
                                  end: Alignment.topCenter,
                                  colors: [
                                    AppColors.canvas.withValues(alpha: 0.9),
                                    Colors.transparent,
                                  ],
                                ),
                              ),
                              child: ExcludeFocus(
                                child: Align(
                                  alignment: Alignment.centerLeft,
                                  child: AmberPlayChip(
                                    onPressed: widget.onTap,
                                    size: 30,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: PosterCard._captionGap),
                  Text(
                    widget.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppType.body(
                      size: PosterCard._titleSize,
                      weight: FontWeight.w500,
                      height: PosterCard._lineHeight,
                    ),
                  ),
                  const SizedBox(height: PosterCard._titleGap),
                  Text(
                    widget.meta,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppType.body(
                      size: PosterCard._metaSize,
                      height: PosterCard._lineHeight,
                      color: AppColors.foregroundFaint,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
    decoration: BoxDecoration(
      color: AppColors.canvas.withValues(alpha: 0.6),
      borderRadius: BorderRadius.circular(6),
    ),
    child: Text(
      text,
      style: AppType.mono(
        size: 9,
        letterSpacingEm: 0.1,
        color: Colors.white.withValues(alpha: 0.72),
      ),
    ),
  );
}

/// The wide 2:1 "lead" card that opens every VOD row.
class LeadCard extends StatefulWidget {
  const LeadCard({
    required this.title,
    required this.meta,
    required this.synopsis,
    required this.artworkUrl,
    required this.onPlay,
    required this.onDetails,
    this.width = 470,
    super.key,
  });

  final String title;
  final String meta;
  final String? synopsis;
  final String? artworkUrl;
  final VoidCallback onPlay;
  final VoidCallback onDetails;
  final double width;

  /// Fixed 2:1-ish key-art height from the design (470 × 290).
  static const double height = 290;

  @override
  State<LeadCard> createState() => _LeadCardState();
}

class _LeadCardState extends State<LeadCard> {
  bool _hovered = false;
  bool _focused = false;

  bool get _active => _hovered || _focused;

  @override
  Widget build(BuildContext context) {
    final glow = AppColors.tintFor(widget.title);

    return SizedBox(
      width: widget.width,
      // The card has two actions: the buttons stay the focus stops and this
      // wrapper only reflects that focus is somewhere inside it. It must be
      // an observe-only `Focus`, not `FocusableActionDetector` — an enabled
      // one is ALWAYS a focus stop of its own, because its `canRequestFocus`
      // is not settable by the caller and resolves to `widget.enabled`
      // (actions.dart:1342-1345): nothing in this app sets
      // `MediaQueryData.navigationMode`, and Flutter's default is
      // `NavigationMode.traditional` with no platform auto-detection, so the
      // `directional` branch that would force it true never applies. Either
      // way the D-pad would stop here as well as on each button.
      child: Focus(
        canRequestFocus: false,
        skipTraversal: true,
        // Invoked with focusNode.hasFocus, which is true when focus is on
        // this node OR any descendant (focus_scope.dart:686) — exactly the
        // semantics wanted here.
        onFocusChange: (value) {
          if (value != _focused) setState(() => _focused = value);
        },
        child: MouseRegion(
          onEnter: (_) => setState(() => _hovered = true),
          onExit: (_) => setState(() => _hovered = false),
          child: AnimatedSlide(
            offset: Offset(0, _active ? -0.03 : 0),
            duration: AppMotion.slow,
            curve: AppMotion.spatial,
            child: AnimatedContainer(
              duration: AppMotion.slow,
              curve: AppMotion.spatial,
              decoration: BoxDecoration(
                borderRadius: const BorderRadius.all(AppRadius.panelSmall),
                border: Border.all(
                  color: _active
                      ? Colors.white.withValues(alpha: 0.16)
                      : AppColors.borderStrong,
                ),
                boxShadow: _active
                    ? [
                        BoxShadow(
                          color: glow.withValues(alpha: 0.65),
                          blurRadius: 90,
                          offset: const Offset(0, 40),
                        ),
                      ]
                    : null,
              ),
              clipBehavior: Clip.antiAlias,
              child: SizedBox(
                height: LeadCard.height,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Artwork(
                      url: widget.artworkUrl,
                      seed: widget.title,
                      decodeWidth: widget.width.round(),
                      placeholderLabel: '[ key art 2:1 ]',
                    ),
                    DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.bottomCenter,
                          end: Alignment.topCenter,
                          colors: [
                            AppColors.canvas.withValues(alpha: 0.94),
                            AppColors.canvas.withValues(alpha: 0.2),
                          ],
                          stops: const [0.08, 0.62],
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          Text(
                            widget.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: AppType.display(
                              size: 30,
                              letterSpacingEm: -0.03,
                            ),
                          ),
                          const SizedBox(height: 10),
                          MonoLabel(
                            widget.meta,
                            size: 10,
                            letterSpacingEm: 0.14,
                            color: Colors.white.withValues(alpha: 0.5),
                          ),
                          if (widget.synopsis != null &&
                              widget.synopsis!.isNotEmpty) ...[
                            const SizedBox(height: 10),
                            Text(
                              widget.synopsis!,
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                              style: AppType.body(
                                size: 13.5,
                                color: AppColors.foregroundMuted,
                              ),
                            ),
                          ],
                          const SizedBox(height: 16),
                          Row(
                            children: [
                              AmberButton(
                                label: 'Reproducir',
                                compact: true,
                                onPressed: widget.onPlay,
                              ),
                              const SizedBox(width: 10),
                              GhostButton(
                                label: 'Detalles',
                                onPressed: widget.onDetails,
                              ),
                            ],
                          ),
                        ],
                      ),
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

/// The 16:9 still with a cyan progress stripe used by "Continuar viendo".
///
/// On pointer devices these sit rotated in 3D and straighten on hover, which
/// is the design's most distinctive gesture.
class ResumeCard extends StatelessWidget {
  const ResumeCard({
    required this.progress,
    required this.onTap,
    required this.onRemove,
    this.width = 250,
    this.spatial = true,
    super.key,
  });

  final ProgressEntity progress;
  final VoidCallback onTap;
  final VoidCallback onRemove;
  final double width;

  /// Disabled on touch, where there is no hover to straighten the card.
  final bool spatial;

  @override
  Widget build(BuildContext context) {
    // The non-spatial branch below wraps the card in a `FocusRing`, whose
    // border is real padding rather than paint-only (see `FocusRing.inset`).
    // The card is sized to the caller's exact [width] budget, so that inset
    // has to come back out of the content or the ring would grow the card
    // past what the carousel laid out for it.
    final cardWidth = spatial ? width : width - FocusRing.inset;
    final card = SizedBox(
      width: cardWidth,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            height: cardWidth * 0.568,
            decoration: BoxDecoration(
              borderRadius: const BorderRadius.all(AppRadius.card),
              border: Border.all(color: AppColors.borderStrong),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x99000000),
                  blurRadius: 50,
                  offset: Offset(-18, 24),
                ),
              ],
            ),
            clipBehavior: Clip.antiAlias,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Artwork(
                  url: progress.artworkUrl,
                  seed: progress.title,
                  decodeWidth: cardWidth.round(),
                  placeholderLabel: '[ still 16:9 ]',
                ),
                Positioned(
                  left: 12,
                  top: 12,
                  child: _Badge(text: progress.remainingLabel),
                ),
                Positioned(
                  right: 8,
                  top: 8,
                  child: _RemoveButton(onTap: onRemove),
                ),
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: ProgressStripe(fraction: progress.fraction),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Text(
            progress.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppType.body(
              size: 15,
              weight: FontWeight.w500,
              height: 1.2,
            ),
          ),
          if (progress.subtitle != null) ...[
            const SizedBox(height: 4),
            Text(
              progress.subtitle!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppType.body(
                size: 13,
                height: 1.2,
                color: AppColors.foregroundFaint,
              ),
            ),
          ],
        ],
      ),
    );

    // The observe-only wrapper goes OUTSIDE the focus stop, not inside it.
    // `hasFocus` is `hasPrimaryFocus || primaryFocus.ancestors
    // .contains(this)` (focus_manager.dart:766-767), so a node only sees the
    // focus of its DESCENDANTS. With `Focusable` on the outside, `SpatialCard`'s
    // observing node would sit below the one holding focus, and the card
    // would never straighten out with the remote.
    return spatial
        ? SpatialCard(
            child: Focusable(
              onTap: onTap,
              builder: (context, state) => card,
            ),
          )
        : Focusable(
            onTap: onTap,
            // No 3D straightening here (that's what `spatial` opts into), so
            // the ring is the only way a focused card is distinguishable
            // from an unfocused one.
            builder: (context, state) => FocusRing(
              visible: state.focused,
              radius: AppRadius.card,
              child: card,
            ),
          );
  }
}

class _RemoveButton extends StatelessWidget {
  const _RemoveButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: 'Quitar de Continuar viendo',
    child: Semantics(
      button: true,
      label: 'Quitar de Continuar viendo',
      child: Focusable(
        onTap: onTap,
        builder: (context, state) => FocusRing(
          visible: state.focused,
          radius: AppRadius.pill,
          child: Container(
            width: 24,
            height: 24,
            decoration: BoxDecoration(
              color: AppColors.canvas.withValues(alpha: 0.6),
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.close_rounded,
              size: 14,
              color: Colors.white.withValues(alpha: state.active ? 1 : 0.7),
            ),
          ),
        ),
      ),
    ),
  );
}
