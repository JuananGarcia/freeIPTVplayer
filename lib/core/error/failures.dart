/// Base class for everything the UI is allowed to show the user.
///
/// Data sources translate their own exceptions (Dio, IO, SQLite, parser) into
/// one of these, so presentation code never has to know about transport
/// details and every error surfaces with a human-readable Spanish message.
sealed class Failure implements Exception {
  const Failure(this.message, {this.cause});

  /// User-facing message. Already localised, safe to render directly.
  final String message;

  /// Original error, for logging only — never shown.
  final Object? cause;

  @override
  String toString() => '$runtimeType: $message';
}

/// No connectivity, DNS failure, timeout.
class NetworkFailure extends Failure {
  const NetworkFailure([
    super.message = 'No se pudo conectar. Revisa tu conexión a internet.',
    Object? cause,
  ]) : super(cause: cause);

  const NetworkFailure.timeout()
    : super('La lista tardó demasiado en responder. Inténtalo de nuevo.');

  NetworkFailure.status(int statusCode)
    : super(
        switch (statusCode) {
          401 || 403 => 'Acceso denegado por el servidor de la lista (error $statusCode). '
              'Comprueba usuario y contraseña.',
          404 => 'La lista ya no existe en esa dirección (error 404).',
          >= 500 => 'El servidor de la lista está fallando (error $statusCode). '
              'Inténtalo más tarde.',
          _ => 'El servidor respondió con un error $statusCode.',
        },
      );
}

/// The source responded, but the payload is not a usable M3U.
class ParseFailure extends Failure {
  const ParseFailure([
    super.message = 'El archivo no parece una lista M3U válida.',
    Object? cause,
  ]) : super(cause: cause);

  const ParseFailure.empty()
    : super('La lista no contiene ningún canal ni contenido reproducible.');

  const ParseFailure.missingHeader()
    : super(
        'Falta la cabecera #EXTM3U. Comprueba que el archivo sea una lista M3U.',
      );
}

/// Local disk / file picker problem.
class StorageFailure extends Failure {
  const StorageFailure([
    super.message = 'No se pudo leer el archivo seleccionado.',
    Object? cause,
  ]) : super(cause: cause);

  const StorageFailure.notFound()
    : super('El archivo ya no está disponible en esa ruta.');
}

/// Database read/write problem.
class DatabaseFailure extends Failure {
  const DatabaseFailure([
    super.message = 'No se pudo guardar la información en el dispositivo.',
    Object? cause,
  ]) : super(cause: cause);
}

/// Playback engine reported an error.
class PlaybackFailure extends Failure {
  const PlaybackFailure([
    super.message = 'No se pudo reproducir este contenido.',
    Object? cause,
  ]) : super(cause: cause);
}

/// User input rejected before it reached any data source.
class ValidationFailure extends Failure {
  const ValidationFailure(super.message);
}

/// Anything we did not anticipate.
class UnknownFailure extends Failure {
  const UnknownFailure([
    super.message = 'Ha ocurrido un error inesperado.',
    Object? cause,
  ]) : super(cause: cause);
}
