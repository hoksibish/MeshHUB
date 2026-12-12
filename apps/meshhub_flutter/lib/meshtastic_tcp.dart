import 'dart:async';
import 'dart:collection';

import 'meshtastic_ble.dart';
import 'radio_tcp.dart';

/// TCP carries the same ToRadio/FromRadio protobufs as BLE, with stream framing.
/// This preview permits configuration reads only, matching the BLE boundary.
class MeshtasticTcpLink implements MeshtasticBleLink {
  MeshtasticTcpLink(this.endpoint)
    : _connection = RadioTcpConnection(
        endpoint: endpoint,
        input: RadioTcpFraming.meshtastic(),
        output: RadioTcpFraming.meshtastic(),
      );

  final RadioTcpEndpoint endpoint;
  final RadioTcpConnection _connection;
  final _data = StreamController<void>.broadcast();
  final _lost = StreamController<void>.broadcast();
  final _queue = Queue<List<int>>();
  StreamSubscription<List<int>>? _frames;
  StreamSubscription<bool>? _states;
  bool _closed = false;

  @override
  Stream<void> get dataAvailable => _data.stream;
  @override
  Stream<void> get disconnected => _lost.stream;

  @override
  Future<void> open(
    String deviceId,
    MeshtasticPinRequest requestPin,
    void Function() cancelPrompt,
  ) async {
    if (_closed || deviceId != endpoint.id) {
      throw StateError('TCP endpoint mismatch or closed link');
    }
    _frames = _connection.frames.listen((frame) {
      if (_closed) return;
      if (_queue.length >= 1024) {
        _lost.add(null);
        unawaited(_connection.close());
        return;
      }
      _queue.add(frame);
      _data.add(null);
    });
    _states = _connection.readiness.listen((ready) {
      if (!ready && !_closed) _lost.add(null);
    });
    await _connection.open();
    if (!_connection.ready || _closed) {
      throw StateError('TCP connection unavailable');
    }
  }

  @override
  Future<void> writeConfigRequest(List<int> bytes) async {
    validateMeshtasticConfigRequest(bytes);
    await _connection.writeFrame(bytes);
  }

  @override
  Future<List<int>> readFromRadio() async {
    if (_closed) throw StateError('TCP link closed');
    return _queue.isEmpty ? [] : _queue.removeFirst();
  }

  @override
  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    await _frames?.cancel();
    await _states?.cancel();
    await _connection.close();
    _queue.clear();
    await _data.close();
    await _lost.close();
  }
}
