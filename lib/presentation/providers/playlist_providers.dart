import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/error/failures.dart';
import '../../domain/entities/playlist_entity.dart';
import '../../domain/repositories/playlist_repository.dart';
import 'repository_providers.dart';
import 'settings_providers.dart';

/// Every saved playlist, live-updating.
final playlistsProvider = StreamProvider<List<PlaylistEntity>>(
  (ref) => ref.watch(playlistRepositoryProvider).watchPlaylists(),
);

/// Which playlist the browsing screens are scoped to.
///
/// `null` means "all lists at once". The value is owned by [settingsProvider]
/// so it survives a restart; this provider is the read-only projection every
/// screen watches.
final activePlaylistIdProvider = Provider<int?>(
  (ref) => ref.watch(settingsProvider.select((s) => s.activePlaylistId)),
);

/// The playlist entity behind [activePlaylistIdProvider], when one is chosen.
final activePlaylistProvider = Provider<PlaylistEntity?>((ref) {
  final id = ref.watch(activePlaylistIdProvider);
  if (id == null) return null;
  final playlists = ref.watch(playlistsProvider).valueOrNull;
  return playlists?.where((p) => p.id == id).firstOrNull;
});

/// Outcome of an add/refresh/delete action, so the UI can show a precise
/// message instead of a generic spinner-then-nothing.
sealed class PlaylistActionState {
  const PlaylistActionState();
}

class PlaylistActionIdle extends PlaylistActionState {
  const PlaylistActionIdle();
}

class PlaylistActionBusy extends PlaylistActionState {
  const PlaylistActionBusy(this.message);

  final String message;
}

class PlaylistActionSuccess extends PlaylistActionState {
  const PlaylistActionSuccess(this.message);

  final String message;
}

class PlaylistActionError extends PlaylistActionState {
  const PlaylistActionError(this.failure);

  final Failure failure;

  String get message => failure.message;
}

/// Drives the "add / refresh / delete playlist" flows in Settings.
class PlaylistManagerNotifier extends Notifier<PlaylistActionState> {
  @override
  PlaylistActionState build() => const PlaylistActionIdle();

  PlaylistRepository get _repository => ref.read(playlistRepositoryProvider);

  Future<PlaylistEntity?> add(PlaylistDraft draft) async {
    state = PlaylistActionBusy(
      switch (draft.sourceType) {
        PlaylistSourceType.url => 'Descargando lista…',
        PlaylistSourceType.file => 'Leyendo archivo…',
        PlaylistSourceType.text => 'Procesando lista…',
      },
    );

    try {
      final playlist = await _repository.addPlaylist(draft);
      state = PlaylistActionSuccess(
        '«${playlist.name}» añadida · ${playlist.totalItems} elementos',
      );
      return playlist;
    } on Failure catch (failure) {
      state = PlaylistActionError(failure);
      return null;
    } catch (error) {
      state = PlaylistActionError(UnknownFailure(
        'No se pudo añadir la lista.',
        error,
      ));
      return null;
    }
  }

  Future<void> refresh(int id) async {
    state = const PlaylistActionBusy('Actualizando lista…');
    try {
      final playlist = await _repository.refreshPlaylist(id);
      state = PlaylistActionSuccess(
        '«${playlist.name}» actualizada · ${playlist.totalItems} elementos',
      );
    } on Failure catch (failure) {
      state = PlaylistActionError(failure);
    } catch (error) {
      state = PlaylistActionError(
        UnknownFailure('No se pudo actualizar la lista.', error),
      );
    }
  }

  Future<void> rename(int id, String name) async {
    try {
      await _repository.renamePlaylist(id, name);
      state = const PlaylistActionSuccess('Nombre actualizado');
    } on Failure catch (failure) {
      state = PlaylistActionError(failure);
    }
  }

  Future<void> delete(int id) async {
    state = const PlaylistActionBusy('Eliminando lista…');
    try {
      await _repository.deletePlaylist(id);
      await ref.read(settingsProvider.notifier).forgetPlaylist(id);
      state = const PlaylistActionSuccess('Lista eliminada');
    } on Failure catch (failure) {
      state = PlaylistActionError(failure);
    } catch (error) {
      state = PlaylistActionError(
        UnknownFailure('No se pudo eliminar la lista.', error),
      );
    }
  }

  void reset() => state = const PlaylistActionIdle();
}

final playlistManagerProvider =
    NotifierProvider<PlaylistManagerNotifier, PlaylistActionState>(
      PlaylistManagerNotifier.new,
    );

/// True while the app has no playlist at all — the onboarding condition.
final hasNoPlaylistsProvider = Provider<bool>((ref) {
  final playlists = ref.watch(playlistsProvider);
  return playlists.maybeWhen(
    data: (list) => list.isEmpty,
    orElse: () => false,
  );
});
