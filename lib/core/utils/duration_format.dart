/// `1:04:32` for anything an hour or longer, `04:32` below that.
///
/// The player's design shows `H:MM:SS`; dropping the hour segment for short
/// content keeps the two timecode columns from jumping in width.
String formatTimecode(Duration duration) {
  final total = duration.isNegative ? Duration.zero : duration;
  final hours = total.inHours;
  final minutes = total.inMinutes.remainder(60).toString().padLeft(2, '0');
  final seconds = total.inSeconds.remainder(60).toString().padLeft(2, '0');
  return hours > 0 ? '$hours:$minutes:$seconds' : '$minutes:$seconds';
}

/// `2 H 08 M` / `48 MIN` — the runtime treatment used on VOD metadata lines.
String formatRuntime(Duration duration) {
  if (duration.inMinutes < 60) return '${duration.inMinutes} MIN';
  final hours = duration.inHours;
  final minutes = duration.inMinutes.remainder(60).toString().padLeft(2, '0');
  return '$hours H $minutes M';
}

/// Relative "hace 3 h" style label for playlist refresh timestamps.
String formatRelative(DateTime moment, {DateTime? now}) {
  final reference = now ?? DateTime.now();
  final difference = reference.difference(moment);

  if (difference.inSeconds < 60) return 'hace un momento';
  if (difference.inMinutes < 60) return 'hace ${difference.inMinutes} min';
  if (difference.inHours < 24) return 'hace ${difference.inHours} h';
  if (difference.inDays == 1) return 'ayer';
  if (difference.inDays < 30) return 'hace ${difference.inDays} días';
  if (difference.inDays < 365) {
    final months = (difference.inDays / 30).floor();
    return 'hace $months ${months == 1 ? 'mes' : 'meses'}';
  }
  final years = (difference.inDays / 365).floor();
  return 'hace $years ${years == 1 ? 'año' : 'años'}';
}
