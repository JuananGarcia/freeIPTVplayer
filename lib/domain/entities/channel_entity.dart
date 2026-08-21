import 'package:equatable/equatable.dart';

import 'media_category.dart';
import 'media_language.dart';

/// Stream resolution advertised by the playlist, parsed out of the title.
enum StreamQuality {
  uhd('4K'),
  fhd('FHD'),
  hd('HD'),
  sd('SD'),
  unknown('—');

  const StreamQuality(this.label);

  final String label;

  static StreamQuality fromName(String? name) {
    if (name == null) return StreamQuality.unknown;
    for (final quality in StreamQuality.values) {
      if (quality.name == name) return quality;
    }
    return StreamQuality.unknown;
  }
}

/// A single live channel parsed from an `#EXTINF` entry.
class ChannelEntity extends Equatable {
  const ChannelEntity({
    required this.id,
    required this.playlistId,
    required this.name,
    required this.url,
    required this.category,
    required this.language,
    this.tvgId,
    this.tvgName,
    this.logoUrl,
    this.rawGroupTitle,
    this.quality = StreamQuality.unknown,
    this.isFavorite = false,
    this.sortIndex = 0,
    this.headers = const {},
  });

  final int id;
  final int playlistId;

  /// Display name, with quality/language markers stripped by the parser.
  final String name;

  final String url;

  /// Normalised bucket used for grouping in the UI.
  final MediaCategory category;

  final MediaLanguage language;

  /// `tvg-id`, used to match EPG data.
  final String? tvgId;

  /// `tvg-name`, often more canonical than the display title.
  final String? tvgName;

  /// `tvg-logo`.
  final String? logoUrl;

  /// Original `group-title` text, kept verbatim for the secondary line.
  final String? rawGroupTitle;

  final StreamQuality quality;
  final bool isFavorite;

  /// Position within the source playlist, so list order stays stable.
  final int sortIndex;

  /// HTTP headers the provider requires — typically a User-Agent and a
  /// Referer. Sending the wrong ones (or none) is answered with 403 by most
  /// portals, so these must reach the player.
  final Map<String, String> headers;

  /// Two/three letter monogram shown when there is no logo, matching the
  /// design's tinted square placeholder.
  String get monogram {
    final words = name
        .split(RegExp(r'[\s\-_·]+'))
        .where((w) => w.isNotEmpty)
        .toList();
    if (words.isEmpty) return '??';
    if (words.length == 1) {
      return words.first.substring(0, words.first.length.clamp(0, 3)).toUpperCase();
    }
    return words.take(3).map((w) => w[0]).join().toUpperCase();
  }

  ChannelEntity copyWith({bool? isFavorite}) => ChannelEntity(
    id: id,
    playlistId: playlistId,
    name: name,
    url: url,
    category: category,
    language: language,
    tvgId: tvgId,
    tvgName: tvgName,
    logoUrl: logoUrl,
    rawGroupTitle: rawGroupTitle,
    quality: quality,
    isFavorite: isFavorite ?? this.isFavorite,
    sortIndex: sortIndex,
    headers: headers,
  );

  @override
  List<Object?> get props => [
    id,
    playlistId,
    name,
    url,
    category,
    language,
    tvgId,
    tvgName,
    logoUrl,
    rawGroupTitle,
    quality,
    isFavorite,
    sortIndex,
    headers,
  ];
}

/// Channels of one category, sub-grouped by language.
///
/// This is the shape the channels screen renders: category header, then a
/// language band per language present inside it.
class CategoryGroup extends Equatable {
  const CategoryGroup({required this.category, required this.languageGroups});

  final MediaCategory category;
  final List<LanguageGroup> languageGroups;

  int get channelCount =>
      languageGroups.fold(0, (sum, group) => sum + group.channels.length);

  @override
  List<Object?> get props => [category, languageGroups];
}

class LanguageGroup extends Equatable {
  const LanguageGroup({required this.language, required this.channels});

  final MediaLanguage language;
  final List<ChannelEntity> channels;

  @override
  List<Object?> get props => [language, channels];
}
