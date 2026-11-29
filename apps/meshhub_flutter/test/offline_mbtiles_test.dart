import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:meshhub_flutter/map_workspace.dart';
import 'package:meshhub_flutter/offline_mbtiles.dart';
import 'package:sqlite3/sqlite3.dart';

void makePackage(
  String path, {
  String format = 'png',
  bool attribution = true,
  String bounds = '-180,-85,180,85',
  Uint8List? tile,
}) {
  final db = sqlite3.open(path);
  try {
    db.execute('CREATE TABLE metadata (name TEXT, value TEXT)');
    db.execute(
      'CREATE TABLE tiles (zoom_level INTEGER, tile_column INTEGER, tile_row INTEGER, tile_data BLOB)',
    );
    db.execute(
      'CREATE UNIQUE INDEX tile_index ON tiles (zoom_level, tile_column, tile_row)',
    );
    final metadata = {
      'name': 'Synthetic offline map',
      'format': format,
      'minzoom': '0',
      'maxzoom': '2',
      'bounds': bounds,
      if (attribution)
        'attribution': '<a href="https://example.org">Synthetic publisher</a>',
    };
    for (final entry in metadata.entries) {
      db.execute('INSERT INTO metadata VALUES (?, ?)', [
        entry.key,
        entry.value,
      ]);
    }
    // XYZ 2/1/0 is TMS 2/1/3. This checks the north/south inversion.
    db.execute('INSERT INTO tiles VALUES (2, 1, 3, ?)', [
      tile ?? Uint8List.fromList([1, 2, 3]),
    ]);
  } finally {
    db.dispose();
  }
}

void main() {
  late Directory directory;
  late String path;
  setUp(() async {
    directory = await Directory.systemTemp.createTemp('meshhub-map-test-');
    path = '${directory.path}/region.mbtiles';
  });
  tearDown(() async => directory.delete(recursive: true));

  test(
    'read-only offline map preserves bytes, attribution and TMS coordinates',
    () async {
      makePackage(path);
      final original = await File(path).readAsBytes();
      final archive = await OfflineMbTiles.open(path);
      expect(archive.name, 'Synthetic offline map');
      expect(archive.attribution, 'Synthetic publisher (https://example.org)');
      expect(await archive.readTile(2, 1, 0), [1, 2, 3]);
      expect(await archive.readTile(2, 1, 3), isNull);
      expect(await archive.readTile(3, 1, 0), isNull);
      expect(await archive.readTile(2, -1, 0), isNull);
      await archive.close();
      expect(await File(path).readAsBytes(), original);
      expect(await archive.readTile(2, 1, 0), isNull);
    },
  );

  test(
    'vector formats, bad metadata and unattributed maps are explicit failures',
    () async {
      makePackage(path, format: 'pbf');
      await expectLater(OfflineMbTiles.open(path), throwsFormatException);
      await File(path).delete();
      makePackage(path, attribution: false);
      await expectLater(OfflineMbTiles.open(path), throwsFormatException);
      final attributed = await OfflineMbTiles.open(
        path,
        attribution: 'User-supplied publisher',
      );
      expect(attributed.attribution, 'User-supplied publisher');
      await attributed.close();
      await File(path).delete();
      makePackage(path, bounds: '170,-30,-170,30');
      await expectLater(OfflineMbTiles.open(path), throwsFormatException);
    },
  );

  test(
    'oversized blobs are not loaded; malformed files never become writable',
    () async {
      makePackage(path, tile: Uint8List(2 * 1024 * 1024 + 1));
      final archive = await OfflineMbTiles.open(path);
      expect(await archive.readTile(2, 1, 0), isNull);
      await archive.close();
      final bad = File('${directory.path}/invalid.mbtiles');
      await bad.writeAsString('Not SQLite');
      await expectLater(OfflineMbTiles.open(bad.path), throwsFormatException);
      expect(await bad.readAsString(), 'Not SQLite');
    },
  );

  test(
    'switching away from offline cannot silently enable network use',
    () async {
      makePackage(path);
      final workspace = MapWorkspace();
      workspace.setOnline(true);
      expect(await workspace.openOffline(path), isTrue);
      expect(workspace.useOffline, isTrue);
      await workspace.removeOffline();
      expect(workspace.archive, isNull);
      expect(workspace.onlineEnabled, isFalse);
      expect(
        await workspace.openOffline('/tmp/nonexistent-meshhub.mbtiles'),
        isFalse,
      );
      expect(workspace.error, isNotNull);
      workspace.dispose();
    },
  );
}
