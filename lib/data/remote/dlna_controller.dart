import 'package:dio/dio.dart';
import 'package:xml/xml.dart';

import '../../core/error/failures.dart';
import '../../domain/entities/cast_device.dart';

/// Drives one DLNA renderer over SOAP.
///
/// UPnP AVTransport is a small, well-specified API: set the URI, play, pause,
/// seek, stop, and poll for position. Everything is a SOAP envelope POSTed to
/// the device's control URL.
class DlnaController {
  DlnaController({required this.device, Dio? dio})
    : _dio = dio ?? _defaultDio() {
    if (device.controlUrl == null) {
      throw const PlaybackFailure(
        'Este dispositivo no admite recibir vídeo.',
      );
    }
  }

  final CastDevice device;
  final Dio _dio;

  static const _service = 'urn:schemas-upnp-org:service:AVTransport:1';

  static Dio _defaultDio() => Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 5),
      receiveTimeout: const Duration(seconds: 10),
      contentType: 'text/xml; charset="utf-8"',
      responseType: ResponseType.plain,
      validateStatus: (_) => true,
    ),
  );

  /// Loads [url] on the renderer and starts it.
  Future<void> setAndPlay({
    required String url,
    required String title,
    bool isLive = false,
  }) async {
    await _invoke('SetAVTransportURI', {
      'InstanceID': '0',
      'CurrentURI': url,
      'CurrentURIMetaData': _metadata(url: url, title: title, isLive: isLive),
    });
    await play();
  }

  Future<void> play() =>
      _invoke('Play', {'InstanceID': '0', 'Speed': '1'});

  Future<void> pause() => _invoke('Pause', {'InstanceID': '0'});

  Future<void> stop() => _invoke('Stop', {'InstanceID': '0'});

  Future<void> seek(Duration position) => _invoke('Seek', {
    'InstanceID': '0',
    'Unit': 'REL_TIME',
    'Target': _timecode(position),
  });

  /// Reads the renderer's current position and duration.
  ///
  /// Returns null when the device does not answer — polling must never break
  /// the session.
  Future<({Duration position, Duration duration})?> positionInfo() async {
    try {
      final body = await _invoke('GetPositionInfo', {'InstanceID': '0'});
      final document = XmlDocument.parse(body);
      final position = _parseTimecode(_value(document, 'RelTime'));
      final duration = _parseTimecode(_value(document, 'TrackDuration'));
      if (position == null) return null;
      return (position: position, duration: duration ?? Duration.zero);
    } on Exception {
      return null;
    }
  }

  /// Reads the transport state (`PLAYING`, `PAUSED_PLAYBACK`, `STOPPED`…).
  Future<CastPlaybackState?> transportState() async {
    try {
      final body = await _invoke('GetTransportInfo', {'InstanceID': '0'});
      final document = XmlDocument.parse(body);
      return switch (_value(document, 'CurrentTransportState')) {
        'PLAYING' => CastPlaybackState.playing,
        'PAUSED_PLAYBACK' || 'PAUSED_RECORDING' => CastPlaybackState.paused,
        'TRANSITIONING' => CastPlaybackState.buffering,
        'STOPPED' || 'NO_MEDIA_PRESENT' => CastPlaybackState.stopped,
        _ => null,
      };
    } on Exception {
      return null;
    }
  }

  /// Volume lives on RenderingControl, a sibling service at the same host.
  Future<void> setVolume(double volume) async {
    final control = device.controlUrl;
    if (control == null) return;
    final renderingUrl = control.replaceAll('AVTransport', 'RenderingControl');
    await _post(
      url: renderingUrl,
      service: 'urn:schemas-upnp-org:service:RenderingControl:1',
      action: 'SetVolume',
      arguments: {
        'InstanceID': '0',
        'Channel': 'Master',
        'DesiredVolume': volume.clamp(0, 100).round().toString(),
      },
    );
  }

  // --- SOAP plumbing ------------------------------------------------------

  Future<String> _invoke(String action, Map<String, String> arguments) => _post(
    url: device.controlUrl!,
    service: _service,
    action: action,
    arguments: arguments,
  );

  Future<String> _post({
    required String url,
    required String service,
    required String action,
    required Map<String, String> arguments,
  }) async {
    final body = _envelope(service, action, arguments);

    try {
      final response = await _dio.post<String>(
        url,
        data: body,
        options: Options(
          headers: {
            'SOAPACTION': '"$service#$action"',
            'Content-Type': 'text/xml; charset="utf-8"',
          },
        ),
      );

      final status = response.statusCode ?? 0;
      if (status >= 200 && status < 300) return response.data ?? '';

      throw PlaybackFailure(_soapError(response.data) ??
          'El televisor rechazó la orden «$action» (error $status).');
    } on DioException catch (error) {
      throw PlaybackFailure(
        'Se perdió la conexión con «${device.name}».',
        error,
      );
    }
  }

  static String _envelope(
    String service,
    String action,
    Map<String, String> arguments,
  ) {
    final body = StringBuffer();
    for (final MapEntry(key: name, value: value) in arguments.entries) {
      body.write('<$name>${_escape(value)}</$name>');
    }
    return '<?xml version="1.0" encoding="utf-8"?>'
        '<s:Envelope xmlns:s="http://schemas.xmlsoap.org/soap/envelope/" '
        's:encodingStyle="http://schemas.xmlsoap.org/soap/encoding/">'
        '<s:Body>'
        '<u:$action xmlns:u="$service">$body</u:$action>'
        '</s:Body></s:Envelope>';
  }

  /// DIDL-Lite metadata. Many renderers refuse a URI without it, and the ones
  /// that accept a bare URI still show "Unknown" without a title.
  static String _metadata({
    required String url,
    required String title,
    required bool isLive,
  }) {
    // Live streams must be advertised as such or TVs try to seek them.
    final protocolInfo = url.toLowerCase().contains('.m3u8')
        ? 'http-get:*:application/vnd.apple.mpegurl:*'
        : 'http-get:*:video/mp4:*';
    final upnpClass = isLive
        ? 'object.item.videoItem.videoBroadcast'
        : 'object.item.videoItem';

    final didl =
        '<DIDL-Lite '
        'xmlns="urn:schemas-upnp-org:metadata-1-0/DIDL-Lite/" '
        'xmlns:dc="http://purl.org/dc/elements/1.1/" '
        'xmlns:upnp="urn:schemas-upnp-org:metadata-1-0/upnp/">'
        '<item id="0" parentID="-1" restricted="1">'
        '<dc:title>${_escape(title)}</dc:title>'
        '<upnp:class>$upnpClass</upnp:class>'
        '<res protocolInfo="$protocolInfo">${_escape(url)}</res>'
        '</item></DIDL-Lite>';

    // The metadata travels as text inside the SOAP body, so it is escaped
    // a second time by the envelope builder.
    return didl;
  }

  static String _escape(String value) => value
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;')
      .replaceAll('"', '&quot;');

  static String? _value(XmlDocument document, String name) {
    final element = document.findAllElements(name).firstOrNull;
    final text = element?.innerText.trim();
    return (text == null || text.isEmpty) ? null : text;
  }

  /// Pulls the human-readable part out of a UPnP fault, when there is one.
  static String? _soapError(String? body) {
    if (body == null || body.isEmpty) return null;
    try {
      final document = XmlDocument.parse(body);
      final description = _value(document, 'errorDescription');
      final code = _value(document, 'errorCode');
      if (description == null) return null;
      return code == null
          ? 'El televisor respondió: $description'
          : 'El televisor respondió: $description ($code)';
    } on XmlException {
      return null;
    }
  }

  /// `H:MM:SS` — the only format AVTransport accepts.
  static String _timecode(Duration duration) {
    final hours = duration.inHours;
    final minutes = duration.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = duration.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$hours:$minutes:$seconds';
  }

  static Duration? _parseTimecode(String? value) {
    if (value == null) return null;
    // Some devices report "NOT_IMPLEMENTED" instead of a time.
    final parts = value.split(':');
    if (parts.length != 3) return null;
    final hours = int.tryParse(parts[0]);
    final minutes = int.tryParse(parts[1]);
    final seconds = double.tryParse(parts[2]);
    if (hours == null || minutes == null || seconds == null) return null;
    return Duration(
      hours: hours,
      minutes: minutes,
      seconds: seconds.round(),
    );
  }
}
