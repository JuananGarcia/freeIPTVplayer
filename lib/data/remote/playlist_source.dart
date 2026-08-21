import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';

import '../../core/error/failures.dart';

/// Fetches raw M3U text from wherever the user pointed us.
///
/// Every transport error is translated into a [Failure] here so that the
/// repository above never sees a `DioException` or a `FileSystemException`.
class PlaylistSource {
  PlaylistSource({Dio? dio}) : _dio = dio ?? _defaultDio();

  final Dio _dio;

  /// Provider portals are slow and often send multi-megabyte lists, so the
  /// receive timeout is generous while the connect timeout stays short.
  static Dio _defaultDio() => Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 20),
      receiveTimeout: const Duration(minutes: 3),
      sendTimeout: const Duration(seconds: 30),
      followRedirects: true,
      maxRedirects: 5,
      responseType: ResponseType.bytes,
      // Many IPTV portals reject unknown agents outright.
      headers: const {
        'User-Agent': 'VLC/3.0.20 LibVLC/3.0.20',
        'Accept': '*/*',
      },
      // We want to inspect the status ourselves to build a good message.
      validateStatus: (_) => true,
    ),
  );

  /// Downloads a remote playlist.
  ///
  /// Throws [ValidationFailure] for a malformed URL, [NetworkFailure] for
  /// transport or HTTP errors.
  Future<String> fetchFromUrl(String rawUrl) async {
    final uri = Uri.tryParse(rawUrl.trim());
    if (uri == null || !uri.hasScheme || uri.host.isEmpty) {
      throw const ValidationFailure(
        'La dirección no es válida. Debe empezar por http:// o https://',
      );
    }
    if (uri.scheme != 'http' && uri.scheme != 'https') {
      throw const ValidationFailure(
        'Solo se admiten direcciones http:// y https://',
      );
    }

    try {
      final response = await _dio.getUri<List<int>>(uri);
      final status = response.statusCode ?? 0;
      if (status < 200 || status >= 300) {
        throw NetworkFailure.status(status);
      }

      final bytes = response.data;
      if (bytes == null || bytes.isEmpty) {
        throw const ParseFailure.empty();
      }
      return _decode(bytes);
    } on DioException catch (error) {
      throw _mapDioError(error);
    } on Failure {
      rethrow;
    } catch (error) {
      throw NetworkFailure(
        'No se pudo descargar la lista.',
        error,
      );
    }
  }

  /// Reads a playlist the user picked from disk.
  Future<String> readFromFile(String path) async {
    try {
      final file = File(path);
      if (!await file.exists()) {
        throw const StorageFailure.notFound();
      }
      final bytes = await file.readAsBytes();
      if (bytes.isEmpty) throw const ParseFailure.empty();
      return _decode(bytes);
    } on Failure {
      rethrow;
    } on FileSystemException catch (error) {
      throw StorageFailure(
        'No se pudo leer «${_basename(path)}». ${error.osError?.message ?? ''}'
            .trim(),
        error,
      );
    }
  }

  /// M3U files are usually UTF-8 but Windows-authored ones are often Latin-1.
  /// Try UTF-8 first and fall back rather than throwing on a stray byte.
  static String _decode(List<int> bytes) {
    try {
      return utf8.decode(bytes);
    } on FormatException {
      return latin1.decode(bytes, allowInvalid: true);
    }
  }

  static Failure _mapDioError(DioException error) => switch (error.type) {
    DioExceptionType.connectionTimeout ||
    DioExceptionType.receiveTimeout ||
    DioExceptionType.sendTimeout => const NetworkFailure.timeout(),
    DioExceptionType.badResponse => NetworkFailure.status(
      error.response?.statusCode ?? 0,
    ),
    DioExceptionType.connectionError => NetworkFailure(
      'No se pudo conectar con el servidor de la lista. '
      'Comprueba la dirección y tu conexión.',
      error,
    ),
    DioExceptionType.cancel => const NetworkFailure('Descarga cancelada.'),
    DioExceptionType.badCertificate => NetworkFailure(
      'El certificado del servidor no es válido.',
      error,
    ),
    _ => NetworkFailure('No se pudo descargar la lista.', error),
  };

  static String _basename(String path) =>
      path.split(Platform.pathSeparator).last;
}
