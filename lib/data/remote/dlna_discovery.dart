import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:xml/xml.dart';

import '../../domain/entities/cast_device.dart';

/// Finds DLNA/UPnP media renderers on the local network.
///
/// The protocol is SSDP: a multicast `M-SEARCH` over UDP to 239.255.255.250,
/// then an HTTP GET of each responder's device description to learn its name
/// and its AVTransport control endpoint.
///
/// Implemented directly rather than via a plugin so the same code runs on
/// macOS, Windows, Android and iOS with no platform channels.
class DlnaDiscovery {
  DlnaDiscovery({Dio? dio}) : _dio = dio ?? _defaultDio();

  final Dio _dio;

  static const _multicastAddress = '239.255.255.250';
  static const _multicastPort = 1900;

  /// The device type every media renderer advertises.
  static const _rendererType = 'urn:schemas-upnp-org:device:MediaRenderer:1';

  static Dio _defaultDio() => Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 4),
      receiveTimeout: const Duration(seconds: 6),
      validateStatus: (status) => status != null && status < 500,
    ),
  );

  /// Runs one discovery sweep, yielding devices as their descriptions load.
  ///
  /// Never throws: a network without renderers, or a platform that blocks
  /// multicast, simply produces nothing.
  Stream<CastDevice> discover({
    Duration timeout = const Duration(seconds: 5),
  }) async* {
    RawDatagramSocket? socket;
    final controller = StreamController<CastDevice>();
    final seenLocations = <String>{};

    try {
      socket = await RawDatagramSocket.bind(
        InternetAddress.anyIPv4,
        0,
        reuseAddress: true,
      );
      socket.broadcastEnabled = true;
      // Renderers are on the local segment; one hop is enough and keeps the
      // packet off the wider network.
      socket.multicastHops = 2;
    } on SocketException {
      // No network, or the platform refused the bind (sandboxes do this).
      await controller.close();
      return;
    }

    final request =
        'M-SEARCH * HTTP/1.1\r\n'
        'HOST: $_multicastAddress:$_multicastPort\r\n'
        'MAN: "ssdp:discover"\r\n'
        // Seconds the responder may wait before answering, to avoid a storm.
        'MX: 2\r\n'
        'ST: $_rendererType\r\n'
        '\r\n';

    final pending = <Future<void>>[];

    socket.listen((event) {
      if (event != RawSocketEvent.read) return;
      final datagram = socket!.receive();
      if (datagram == null) return;

      final location = _headerValue(
        String.fromCharCodes(datagram.data),
        'location',
      );
      if (location == null || !seenLocations.add(location)) return;

      pending.add(
        _describe(location).then((device) {
          if (device != null && !controller.isClosed) controller.add(device);
        }),
      );
    });

    try {
      socket.send(
        request.codeUnits,
        InternetAddress(_multicastAddress),
        _multicastPort,
      );
    } on SocketException {
      socket.close();
      await controller.close();
      return;
    }

    // Re-send once: UDP is lossy and some TVs miss the first probe.
    Timer(const Duration(milliseconds: 900), () {
      try {
        socket?.send(
          request.codeUnits,
          InternetAddress(_multicastAddress),
          _multicastPort,
        );
      } on SocketException {
        // The sweep is best-effort.
      }
    });

    Timer(timeout, () async {
      socket?.close();
      // Let in-flight description fetches finish before closing the stream.
      await Future.wait(pending);
      if (!controller.isClosed) await controller.close();
    });

    yield* controller.stream;
  }

  /// Fetches and parses a device description document.
  Future<CastDevice?> _describe(String location) async {
    try {
      final response = await _dio.getUri<String>(Uri.parse(location));
      final body = response.data;
      if (body == null || body.isEmpty) return null;

      final document = XmlDocument.parse(body);
      final device = document.findAllElements('device').firstOrNull;
      if (device == null) return null;

      final controlUrl = _avTransportControlUrl(document, location);
      // Without AVTransport we cannot tell it to play anything.
      if (controlUrl == null) return null;

      final name =
          _text(device, 'friendlyName') ??
          _text(device, 'modelName') ??
          'Dispositivo DLNA';

      return CastDevice(
        id: _text(device, 'UDN') ?? location,
        name: name,
        protocol: CastProtocol.dlna,
        model: _text(device, 'modelName'),
        manufacturer: _text(device, 'manufacturer'),
        controlUrl: controlUrl,
      );
    } on DioException {
      return null;
    } on XmlException {
      return null;
    } on FormatException {
      return null;
    }
  }

  /// Locates the AVTransport service and resolves its control URL against the
  /// description's own address, since most devices publish a relative path.
  static String? _avTransportControlUrl(XmlDocument document, String location) {
    for (final service in document.findAllElements('service')) {
      final type = _text(service, 'serviceType') ?? '';
      if (!type.contains('AVTransport')) continue;
      final control = _text(service, 'controlURL');
      if (control == null || control.isEmpty) continue;
      return Uri.parse(location).resolve(control).toString();
    }
    return null;
  }

  static String? _text(XmlNode parent, String name) {
    final element = parent.findAllElements(name).firstOrNull;
    final value = element?.innerText.trim();
    return (value == null || value.isEmpty) ? null : value;
  }

  /// Case-insensitive lookup in an SSDP response's headers.
  static String? _headerValue(String response, String header) {
    final needle = '$header:'.toLowerCase();
    for (final line in response.split(RegExp(r'\r\n|\n'))) {
      if (line.toLowerCase().startsWith(needle)) {
        return line.substring(needle.length).trim();
      }
    }
    return null;
  }
}
