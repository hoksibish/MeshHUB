import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:sqlite3/sqlite3.dart';

/// A read-only raster MBTiles connection on a worker isolate. Map packages are
/// opened in place; neither radio locations nor package paths are persisted.
class OfflineMbTiles {
  OfflineMbTiles._(
    this._isolate,
    this._port,
    this._subscription,
    this.metadata,
  );
  final Isolate _isolate;
  final ReceivePort _port;
  final StreamSubscription<dynamic> _subscription;
  final Map<String, String> metadata;
  late SendPort _commands;
  final _pending = <int, Completer<Uint8List?>>{};
  int _next = 0;
  bool _closed = false;
  String get name => metadata['name']!;
  String get attribution => metadata['attribution']!;
  int get minZoom => int.parse(metadata['minzoom']!);
  int get maxZoom => int.parse(metadata['maxzoom']!);
  List<double> get bounds =>
      metadata['bounds']!.split(',').map(double.parse).toList();

  static Future<OfflineMbTiles> open(
    String path, {
    String attribution = '',
  }) async {
    if (!path.startsWith('/') ||
        !path.toLowerCase().endsWith('.mbtiles') ||
        !await File(path).exists()) {
      throw const FormatException(
        'Choose an existing absolute .mbtiles file path.',
      );
    }
    final port = ReceivePort();
    final opened = Completer<List<dynamic>>();
    OfflineMbTiles? archive;
    final subscription = port.listen((dynamic message) {
      final data = message as List<dynamic>;
      if (!opened.isCompleted) {
        opened.complete(data);
      } else {
        final pending = archive?._pending.remove(data[0]);
        if (data[1] == 'error') {
          pending?.completeError(
            const FormatException('Offline map tile unavailable.'),
          );
        } else {
          pending?.complete(
            data[1] == null
                ? null
                : (data[1] as TransferableTypedData)
                      .materialize()
                      .asUint8List(),
          );
        }
      }
    });
    Isolate? isolate;
    try {
      isolate = await Isolate.spawn(_worker, [
        port.sendPort,
        path,
        attribution,
      ]);
      final result = await opened.future.timeout(const Duration(seconds: 8));
      if (result[0] is! SendPort) throw FormatException(result[1] as String);
      archive = OfflineMbTiles._(
        isolate,
        port,
        subscription,
        Map<String, String>.from(result[1] as Map),
      );
      archive._commands = result[0] as SendPort;
      return archive;
    } catch (_) {
      isolate?.kill(priority: Isolate.immediate);
      await subscription.cancel();
      port.close();
      rethrow;
    }
  }

  Future<Uint8List?> readTile(int z, int x, int y) async {
    if (_closed ||
        z < minZoom ||
        z > maxZoom ||
        x < 0 ||
        y < 0 ||
        x >= 1 << z ||
        y >= 1 << z) {
      return null;
    }
    if (_pending.length >= 128) {
      throw const FormatException('Offline map is busy.');
    }
    final id = _next++;
    final pending = Completer<Uint8List?>();
    _pending[id] = pending;
    _commands.send([id, z, x, y]);
    try {
      return await pending.future.timeout(const Duration(seconds: 5));
    } finally {
      _pending.remove(id);
    }
  }

  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    for (final request in _pending.values) {
      if (!request.isCompleted) request.complete(null);
    }
    _pending.clear();
    _commands.send(null);
    await _subscription.cancel();
    _port.close();
    // Allow the worker to dispose its read-only handle normally. A hung query
    // must not keep an unmounted map alive indefinitely.
    Timer(
      const Duration(seconds: 1),
      () => _isolate.kill(priority: Isolate.immediate),
    );
  }
}

void _worker(List<dynamic> args) {
  final reply = args[0] as SendPort;
  Database? database;
  try {
    database = sqlite3.open(args[1] as String, mode: OpenMode.readOnly);
    database.execute('PRAGMA query_only = ON');
    database.execute('PRAGMA trusted_schema = OFF');
    final rows = database.select('SELECT name, value FROM metadata LIMIT 101');
    if (rows.length > 100) {
      throw const FormatException('Oversized map metadata.');
    }
    final metadata = <String, String>{};
    for (final row in rows) {
      final key = row['name'], value = row['value'];
      if (key is! String ||
          value is! String ||
          key.length > 128 ||
          value.length > 8192 ||
          metadata.containsKey(key)) {
        throw const FormatException('Invalid map metadata.');
      }
      metadata[key] = value;
    }
    if (!['png', 'jpg', 'jpeg', 'webp'].contains(metadata['format'])) {
      throw const FormatException(
        'Use raster PNG/JPEG/WebP MBTiles. Vector PBF packages are not supported in this preview.',
      );
    }
    final min = int.tryParse(metadata['minzoom'] ?? ''),
        max = int.tryParse(metadata['maxzoom'] ?? '');
    final bounds = (metadata['bounds'] ?? '')
        .split(',')
        .map(double.tryParse)
        .toList();
    if ((metadata['name'] ?? '').trim().isEmpty ||
        min == null ||
        max == null ||
        min < 0 ||
        max > 22 ||
        min > max ||
        bounds.length != 4 ||
        bounds.any((n) => n == null || !n.isFinite) ||
        bounds[0]! < -180 ||
        bounds[2]! > 180 ||
        bounds[0]! >= bounds[2]! ||
        bounds[1]! < -85.0511287798066 ||
        bounds[3]! > 85.0511287798066 ||
        bounds[1]! >= bounds[3]!) {
      throw const FormatException(
        'The map needs a name, valid Mercator bounds, and minzoom/maxzoom (0–22). Split packages crossing the date line.',
      );
    }
    final override = (args[2] as String).trim();
    final credit = override.isEmpty ? metadata['attribution'] ?? '' : override;
    final linkedCredit = credit.replaceAllMapped(
      RegExp(
        r"""<a\b[^>]*href\s*=\s*["']([^"']+)["'][^>]*>(.*?)</a>""",
        caseSensitive: false,
        dotAll: true,
      ),
      (match) => '${match[2]} (${match[1]})',
    );
    final plainCredit = linkedCredit
        .replaceAll(RegExp('<[^>]*>'), '')
        .replaceAll('&amp;', '&')
        .replaceAll('&copy;', '©')
        .trim();
    if (plainCredit.isEmpty || plainCredit.length > 2000) {
      throw const FormatException(
        'Supply the map publisher’s attribution before opening this package.',
      );
    }
    metadata['attribution'] = plainCredit;
    // Verify the interface without reading the entire tile archive.
    database.select(
      'SELECT zoom_level, tile_column, tile_row, tile_data FROM tiles LIMIT 0',
    );
    final commands = ReceivePort();
    final db = database;
    reply.send([commands.sendPort, metadata]);
    commands.listen((dynamic message) {
      if (message == null) {
        db.dispose();
        commands.close();
        return;
      }
      final request = message as List<dynamic>;
      try {
        final z = request[1] as int,
            x = request[2] as int,
            y = request[3] as int;
        final rows = db.select(
          'SELECT tile_data FROM tiles WHERE zoom_level = ? AND tile_column = ? AND tile_row = ? AND typeof(tile_data) = ? AND length(tile_data) <= ? LIMIT 1',
          [z, x, (1 << z) - 1 - y, 'blob', 2 * 1024 * 1024],
        );
        final bytes = rows.isEmpty
            ? null
            : rows.first['tile_data'] as Uint8List;
        reply.send([
          request[0],
          bytes == null ? null : TransferableTypedData.fromList([bytes]),
        ]);
      } catch (_) {
        reply.send([request[0], 'error']);
      }
    });
  } catch (error) {
    database?.dispose();
    reply.send([
      'error',
      error is FormatException ? error.message : 'Cannot read this MBTiles package. Check the file and SQLite availability.',
    ]);
  }
}
