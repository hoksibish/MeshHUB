import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:latlong2/latlong.dart';
import 'package:meshhub_domain/meshcore_protocol.dart';

import 'map_sources.dart';
import 'offline_mbtiles.dart';

/// Session-only map choices, retained while navigating between app screens.
class MapWorkspace extends ChangeNotifier {
  MapSource source = MapSource.streets;
  MapSource? customSource;
  OfflineMbTiles? archive;
  bool useOffline = false;
  bool onlineEnabled = false;
  bool repeatersOnly = false;
  bool loading = false;
  String? error;
  LatLng center = const LatLng(20, 0);
  double zoom = 2;
  LatLng? pendingFocus;
  bool _disposed = false;
  int _generation = 0;

  void focusNode(MeshCoreContact node) {
    final position = node.position;
    if (position?.canProject == true) {
      pendingFocus = LatLng(position!.latitude, position.longitude);
    }
  }

  void selectSource(MapSource value) {
    source = value;
    useOffline = false;
    error = null;
    notifyListeners();
  }

  void setOnline(bool value) {
    onlineEnabled = value;
    notifyListeners();
  }

  void setRepeatersOnly(bool value) {
    repeatersOnly = value;
    notifyListeners();
  }

  void selectOffline() {
    if (archive == null) return;
    useOffline = true;
    notifyListeners();
  }

  Future<bool> openOffline(String path, {String attribution = ''}) async {
    final generation = ++_generation;
    loading = true;
    error = null;
    notifyListeners();
    try {
      final next = await OfflineMbTiles.open(
        path.trim(),
        attribution: attribution,
      );
      if (_disposed || generation != _generation) {
        await next.close();
        return false;
      }
      final previous = archive;
      archive = next;
      useOffline = true;
      final bounds = next.bounds;
      center = LatLng((bounds[1] + bounds[3]) / 2, (bounds[0] + bounds[2]) / 2);
      zoom = next.minZoom.toDouble();
      pendingFocus = null;
      await previous?.close();
      return true;
    } catch (e) {
      if (!_disposed && generation == _generation) {
        error = e is FormatException
            ? e.message.toString()
            : 'Offline map could not be opened.';
      }
      return false;
    } finally {
      if (!_disposed && generation == _generation) {
        loading = false;
        notifyListeners();
      }
    }
  }

  Future<void> removeOffline() async {
    _generation++;
    loading = false;
    final old = archive;
    archive = null;
    useOffline = false;
    // Never silently switch from offline to network requests.
    onlineEnabled = false;
    error = null;
    notifyListeners();
    await old?.close();
  }

  @override
  void dispose() {
    _disposed = true;
    _generation++;
    unawaited(archive?.close());
    super.dispose();
  }
}
