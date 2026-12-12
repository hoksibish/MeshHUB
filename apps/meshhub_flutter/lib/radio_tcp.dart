import 'dart:async';
import 'dart:io';

/// A user-entered LAN endpoint; no discovery, credentials or persistence.
class RadioTcpEndpoint {
  RadioTcpEndpoint(String host, this.port) : host = host.trim() {
    final address = InternetAddress.tryParse(this.host);
    final hostname = RegExp(
      r'^(?=.{1,253}$)[a-zA-Z0-9](?:[a-zA-Z0-9.-]*[a-zA-Z0-9])?\.?$',
    );
    if (this.host.isEmpty ||
        (address == null && !hostname.hasMatch(this.host)) ||
        port < 1 ||
        port > 65535) {
      throw ArgumentError('Enter a hostname or IP address and port 1–65535');
    }
  }
  final String host;
  final int port;
  String get id => Uri(scheme: 'tcp', host: host, port: port).toString();
  String get display => '${host.contains(':') ? '[$host]' : host}:$port';
}

/// Bounded incremental framing. Payloads remain protocol-specific.
class RadioTcpFraming {
  RadioTcpFraming.meshCore({bool incoming = true})
    : marker = [incoming ? 0x3e : 0x3c],
      littleEndian = true,
      maxBytes = 176;
  RadioTcpFraming.meshtastic()
    : marker = [0x94, 0xc3],
      littleEndian = false,
      maxBytes = 512;

  final List<int> marker;
  final bool littleEndian;
  final int maxBytes;
  final _buffer = <int>[];
  int? _length;

  List<int> encode(List<int> frame) {
    if (frame.isEmpty ||
        frame.length > maxBytes ||
        frame.any((b) => b < 0 || b > 255)) {
      throw ArgumentError('Invalid radio TCP frame');
    }
    final low = frame.length & 255, high = frame.length >> 8;
    return [
      ...marker,
      if (littleEndian) ...[low, high] else ...[high, low],
      ...frame,
    ];
  }

  void add(List<int> bytes, void Function(List<int>) onFrame) {
    for (final byte in bytes) {
      if (byte < 0 || byte > 255) {
        throw const FormatException('Invalid TCP octet');
      }
      if (_buffer.length < marker.length) {
        if (byte == marker[_buffer.length]) {
          _buffer.add(byte);
        } else {
          _buffer.clear();
          if (byte == marker.first) _buffer.add(byte);
        }
        continue;
      }
      _buffer.add(byte);
      final header = marker.length + 2;
      if (_buffer.length == header) {
        final a = _buffer[marker.length], b = _buffer[marker.length + 1];
        _length = littleEndian ? a | b << 8 : a << 8 | b;
        if (_length! < 1 || _length! > maxBytes) {
          clear();
          throw const FormatException('Invalid TCP frame length');
        }
      }
      if (_length != null && _buffer.length == header + _length!) {
        final frame = List<int>.unmodifiable(_buffer.sublist(header));
        clear();
        onFrame(frame);
      }
    }
  }

  void clear() {
    _buffer.clear();
    _length = null;
  }
}

/// One socket lifetime. Writes are serialized and are never replayed.
class RadioTcpConnection {
  RadioTcpConnection({
    required this.endpoint,
    required this.input,
    required this.output,
  });
  final RadioTcpEndpoint endpoint;
  final RadioTcpFraming input, output;
  final _frames = StreamController<List<int>>.broadcast();
  final _states = StreamController<bool>.broadcast();
  Stream<List<int>> get frames => _frames.stream;
  Stream<bool> get readiness => _states.stream;
  Socket? _socket;
  StreamSubscription<List<int>>? _subscription;
  Future<void> _writeTail = Future.value();
  bool _closed = false, _opening = false;
  bool get ready => !_closed && _socket != null;

  Future<void> open() async {
    if (_closed || _opening || _socket != null) {
      throw StateError('TCP link already used');
    }
    _opening = true;
    try {
      final socket = await Socket.connect(
        endpoint.host,
        endpoint.port,
        timeout: const Duration(seconds: 10),
      );
      if (_closed) {
        socket.destroy();
        throw StateError('TCP connection cancelled');
      }
      _socket = socket;
      socket.setOption(SocketOption.tcpNoDelay, true);
      _subscription = socket.listen(
        (chunk) {
          if (!ready) return;
          try {
            input.add(chunk, (frame) {
              if (ready) _frames.add(frame);
            });
          } on FormatException {
            _lost();
          }
        },
        onError: (Object _) => _lost(),
        onDone: _lost,
      );
      _states.add(true);
    } finally {
      _opening = false;
    }
  }

  void _lost() {
    final socket = _socket;
    if (socket == null) return;
    _socket = null;
    socket.destroy();
    input.clear();
    if (!_closed) _states.add(false);
  }

  Future<void> writeFrame(List<int> frame) async {
    final bytes = output.encode(frame);
    final socket = _socket;
    if (!ready || socket == null) throw StateError('TCP link unavailable');
    final previous = _writeTail;
    final release = Completer<void>();
    _writeTail = release.future;
    try {
      await previous;
      if (!ready || socket != _socket) throw StateError('TCP link changed');
      socket.add(bytes);
      await socket.flush().timeout(const Duration(seconds: 10));
      if (!ready || socket != _socket) {
        throw StateError('TCP write outcome uncertain');
      }
    } catch (_) {
      _lost();
      rethrow;
    } finally {
      release.complete();
    }
  }

  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    final socket = _socket;
    _socket = null;
    socket?.destroy();
    input.clear();
    _states.add(false);
    await _subscription?.cancel();
    await _frames.close();
    await _states.close();
  }
}
