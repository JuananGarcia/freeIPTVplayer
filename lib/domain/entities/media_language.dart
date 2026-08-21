/// Languages the classifier can assign to a stream.
///
/// Kept as a closed enum rather than a free-form string so that grouping,
/// filtering and persistence all agree on the same vocabulary.
enum MediaLanguage {
  spanish('ES', 'Español'),
  english('EN', 'English'),
  french('FR', 'Français'),
  portuguese('PT', 'Português'),
  italian('IT', 'Italiano'),
  german('DE', 'Deutsch'),
  arabic('AR', 'العربية'),
  unknown('??', 'Sin idioma');

  const MediaLanguage(this.code, this.label);

  /// Two-letter tag shown in the UI chips (`ES`, `EN`, `FR`…).
  final String code;

  /// Human readable name for settings and accessibility labels.
  final String label;

  static MediaLanguage fromCode(String? code) {
    if (code == null) return MediaLanguage.unknown;
    final normalized = code.trim().toUpperCase();
    for (final language in MediaLanguage.values) {
      if (language.code == normalized) return language;
    }
    return MediaLanguage.unknown;
  }
}
