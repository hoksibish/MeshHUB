import 'package:meshhub_domain/meshhub_domain.dart';

import 'meshcore_transport.dart';
import 'radio_tcp.dart';

class MeshCoreTcpTransport implements MeshCoreTransport {
  MeshCoreTcpTransport(RadioTcpEndpoint endpoint)
    : selectedId = endpoint.id,
      _connection = RadioTcpConnection(
        endpoint: endpoint,
        input: RadioTcpFraming.meshCore(),
        output: RadioTcpFraming.meshCore(incoming: false),
      );

  final RadioTcpConnection _connection;
  @override
  final String selectedId;
  @override
  MeshProtocol get protocol => MeshProtocol.meshCore;
  @override
  bool get allowPairing => false;
  @override
  bool get ready => _connection.ready;
  @override
  Stream<bool> get readiness => _connection.readiness;
  @override
  Stream<List<int>> get frames => _connection.frames;
  @override
  Future<void> open() => _connection.open();
  @override
  Future<void> writeFrame(List<int> bytes) => _connection.writeFrame(bytes);
  @override
  Future<void> close() => _connection.close();
}
