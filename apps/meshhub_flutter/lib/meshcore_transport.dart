import 'package:meshhub_domain/meshhub_domain.dart';

abstract interface class MeshCoreTransport implements RadioTransport {
  String get selectedId;
  bool get allowPairing;
  bool get ready;
  Stream<bool> get readiness;
}
