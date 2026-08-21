/// Top-level content buckets the channel list groups by.
///
/// `group-title` in an M3U is free text written by whoever built the playlist,
/// so it is normalised into this closed set for the UI while the raw value is
/// preserved on the entity for display.
enum MediaCategory {
  sports('Deportes'),
  news('Noticias'),
  movies('Cine'),
  series('Series'),
  documentary('Documental'),
  kids('Infantil'),
  music('Música'),
  entertainment('Entretenimiento'),
  adult('Adultos'),
  other('Otros');

  const MediaCategory(this.label);

  final String label;

  static MediaCategory fromName(String? name) {
    if (name == null) return MediaCategory.other;
    for (final category in MediaCategory.values) {
      if (category.name == name) return category;
    }
    return MediaCategory.other;
  }
}

/// What kind of stream an `#EXTINF` entry points at.
enum MediaKind {
  live,
  movie,
  series;

  static MediaKind fromName(String? name) {
    if (name == null) return MediaKind.live;
    for (final kind in MediaKind.values) {
      if (kind.name == name) return kind;
    }
    return MediaKind.live;
  }
}
