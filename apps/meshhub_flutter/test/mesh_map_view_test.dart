import 'dart:typed_data';
import 'dart:io';

import 'package:sqlite3/sqlite3.dart';

import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meshhub_flutter/field_session.dart';
import 'package:meshhub_flutter/map_sources.dart';
import 'package:meshhub_flutter/map_workspace.dart';
import 'package:meshhub_flutter/mesh_map_view.dart';

import 'offline_mbtiles_test.dart' show makePackage;
import 'meshcore_nodes_test.dart'
    show HeldContactsRadio, candidate, contact, snapshot;

class FixtureTiles extends TileProvider {
  @override
  ImageProvider getImage(TileCoordinates coordinates, TileLayer options) =>
      MemoryImage(TileProvider.transparentImage);
}

void main() {
  late HeldContactsRadio radio;
  late MeshCoreFieldSession session;
  late MapWorkspace workspace;
  setUp(() async {
    radio = HeldContactsRadio();
    final located = contact(1, 'Synthetic relay');
    final coords = ByteData(8)
      ..setInt32(0, 48858400, Endian.little)
      ..setInt32(4, 2294500, Endian.little);
    located.setRange(136, 144, coords.buffer.asUint8List());
    radio.contactsReply = snapshot([located, contact(2, 'Unlocated')]);
    session = MeshCoreFieldSession(transportFactory: (_) => radio);
    await session.connect(candidate);
    workspace = MapWorkspace();
  });
  tearDown(() async {
    workspace.dispose();
    await session.disconnect();
    session.dispose();
  });

  for (final size in [
    const Size(1200, 900),
    const Size(390, 650),
    const Size(760, 350),
  ]) {
    testWidgets(
      'interactive map renders and switches sources at ${size.width}x${size.height}',
      (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final requested = <MapSource>[];
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: MeshMapView(
                session: session,
                workspace: workspace,
                tileProviderFactory: (source) {
                  requested.add(source);
                  return FixtureTiles();
                },
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(requested, isEmpty);
        expect(find.byType(TileLayer), findsNothing);
        expect(
          tester.widget<MarkerLayer>(find.byType(MarkerLayer)).markers,
          hasLength(1),
        );
        expect(find.textContaining('1 mapped · 1 without'), findsOneWidget);
        final map = tester
            .widget<FlutterMap>(find.byType(FlutterMap))
            .mapController!;
        expect(map.camera.center.latitude, closeTo(48.8584, 0.00001));
        await tester.tap(find.byType(Switch));
        await tester.pumpAndSettle();
        expect(requested, [MapSource.streets]);
        expect(find.text('© OpenStreetMap contributors'), findsOneWidget);
        await tester.tap(find.text('Topographic'));
        await tester.pumpAndSettle();
        expect(requested.last, MapSource.topo);
        expect(
          tester.widget<TileLayer>(find.byType(TileLayer)).maxNativeZoom,
          17,
        );
        await tester.tap(find.text('Repeaters only'));
        await tester.pumpAndSettle();
        expect(
          requested,
          hasLength(2),
          reason: 'source providers must survive ordinary UI rebuilds',
        );
        await tester.tap(find.byType(Switch));
        await tester.pumpAndSettle();
        expect(find.byType(TileLayer), findsNothing);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      },
    );
  }

  testWidgets(
    'marker details report provenance and disappear after disconnect',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: MeshMapView(session: session, workspace: workspace),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Synthetic relay · Repeater'));
      await tester.pumpAndSettle();
      expect(
        find.text('Reported position: 48.858400, 2.294500'),
        findsOneWidget,
      );
      expect(find.textContaining('accuracy is unknown'), findsOneWidget);
      expect(
        find.textContaining('Stored contact; not observed'),
        findsOneWidget,
      );
      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();
      await tester.runAsync(() => session.disconnect());
      await tester.pumpAndSettle();
      expect(
        tester.widget<MarkerLayer>(find.byType(MarkerLayer)).markers,
        isEmpty,
      );
      expect(find.textContaining('0 mapped'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'offline package renders raster tiles without enabling online use',
    (tester) async {
      final directory = (await tester.runAsync(
        () => Directory.systemTemp.createTemp('meshhub-offline-render-'),
      ))!;
      final path = '${directory.path}/render.mbtiles';
      await tester.runAsync(() async {
        makePackage(path);
        final db = sqlite3.open(path);
        db.execute('UPDATE metadata SET value = ? WHERE name IN (?, ?)', [
          '0',
          'minzoom',
          'maxzoom',
        ]);
        db.execute('INSERT INTO tiles VALUES (0, 0, 0, ?)', [
          TileProvider.transparentImage,
        ]);
        db.dispose();
        expect(await workspace.openOffline(path), isTrue);
      });
      var networkProviders = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: MeshMapView(
              session: session,
              workspace: workspace,
              tileProviderFactory: (_) {
                networkProviders++;
                return FixtureTiles();
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      for (
        var attempt = 0;
        attempt < 20 && find.byType(RawImage).evaluate().isEmpty;
        attempt++
      ) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pump();
      }
      expect(find.byType(RawImage), findsWidgets);
      expect(find.textContaining('Some tiles are absent'), findsNothing);
      expect(networkProviders, 0);
      expect(workspace.onlineEnabled, isFalse);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.runAsync(() async {
        await workspace.removeOffline();
        await directory.delete(recursive: true);
      });
    },
  );

  testWidgets('map options expose real navigation and offline/custom sources', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MeshMapView(session: session, workspace: workspace),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Map options'));
    await tester.pumpAndSettle();
    for (final title in [
      'Go to coordinates',
      'Open offline map',
      'Configure map source',
      'Map credits',
    ]) {
      expect(find.text(title), findsOneWidget);
    }
    await tester.tap(find.text('Map credits'));
    await tester.pumpAndSettle();
    expect(find.textContaining('CC BY-SA 3.0'), findsWidgets);
    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();
    await tester.pumpWidget(const SizedBox());
  });
}
