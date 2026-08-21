import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/local/database.dart';
import '../../data/remote/playlist_source.dart';
import '../../data/repositories/channel_repository_impl.dart';
import '../../data/repositories/playlist_repository_impl.dart';
import '../../data/repositories/progress_repository_impl.dart';
import '../../data/repositories/vod_repository_impl.dart';
import '../../data/services/category_classifier.dart';
import '../../data/services/language_classifier.dart';
import '../../data/services/m3u_parser_service.dart';
import '../../domain/repositories/channel_repository.dart';
import '../../domain/repositories/playlist_repository.dart';
import '../../domain/repositories/progress_repository.dart';
import '../../domain/repositories/vod_repository.dart';

/// Composition root.
///
/// Every provider here is overridable in tests — `ProviderScope(overrides: …)`
/// with an in-memory [AppDatabase] is enough to exercise the whole stack.

final databaseProvider = Provider<AppDatabase>((ref) {
  final database = AppDatabase();
  ref.onDispose(database.close);
  return database;
});

final languageClassifierProvider = Provider<LanguageClassifier>(
  (ref) => const LanguageClassifier(),
);

final categoryClassifierProvider = Provider<CategoryClassifier>(
  (ref) => const CategoryClassifier(),
);

final m3uParserProvider = Provider<M3uParserService>(
  (ref) => M3uParserService(
    languageClassifier: ref.watch(languageClassifierProvider),
    categoryClassifier: ref.watch(categoryClassifierProvider),
  ),
);

final playlistSourceProvider = Provider<PlaylistSource>(
  (ref) => PlaylistSource(),
);

final playlistRepositoryProvider = Provider<PlaylistRepository>(
  (ref) => PlaylistRepositoryImpl(
    database: ref.watch(databaseProvider),
    source: ref.watch(playlistSourceProvider),
    parser: ref.watch(m3uParserProvider),
  ),
);

final channelRepositoryProvider = Provider<ChannelRepository>(
  (ref) => ChannelRepositoryImpl(ref.watch(databaseProvider)),
);

final vodRepositoryProvider = Provider<VodRepository>(
  (ref) => VodRepositoryImpl(ref.watch(databaseProvider)),
);

final progressRepositoryProvider = Provider<ProgressRepository>(
  (ref) => ProgressRepositoryImpl(ref.watch(databaseProvider)),
);
