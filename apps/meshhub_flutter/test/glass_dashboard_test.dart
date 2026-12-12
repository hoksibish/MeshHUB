import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meshhub_flutter/meshcore_nodes_view.dart';
import 'package:meshhub_flutter/field_session.dart';
import 'package:meshhub_flutter/main.dart';
import 'package:meshhub_flutter/mesh_glass.dart';
import 'package:meshhub_flutter/mesh_theme.dart';
import 'package:meshhub_flutter/radio_dashboard.dart';

import 'field_session_test.dart' show FieldTransport;
import 'meshcore_nodes_test.dart' show candidate, contact, snapshot;

Future<void> capture(WidgetTester tester, GlobalKey key, String name) async {
  final folder = Platform.environment['MESHHUB_GLASS_PREVIEWS'];
  if (folder == null) return;
  await tester.runAsync(() async {
    final boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await boundary.toImage();
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    await Directory(folder).create(recursive: true);
    await File('$folder/$name.png').writeAsBytes(bytes!.buffer.asUint8List());
    image.dispose();
  });
}

void main() {
  test('glass text stays readable over every background and panel mode', () {
    final palette = MeshHubTheme.meshGlass.palette;
    for (final background in [
      const Color(0xff09191d),
      const Color(0xff19413e),
      const Color(0xff262a30),
    ]) {
      for (final opaque in [true, false]) {
        final panel = Color.alphaBlend(
          palette.buildTheme(opaquePanels: opaque).cardTheme.color!,
          background,
        );
        for (final text in [palette.text, palette.muted]) {
          expect(
            (text.computeLuminance() + 0.05) /
                (panel.computeLuminance() + 0.05),
            greaterThanOrEqualTo(4.5),
          );
        }
      }
    }
  });

  for (final size in [
    const Size(1440, 960),
    const Size(1200, 900),
    const Size(1000, 700),
    const Size(900, 600),
    const Size(390, 844),
  ]) {
    testWidgets(
      'dashboard and node details use session evidence at ${size.width}',
      (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        late FieldTransport radio;
        late MeshCoreFieldSession session;
        await tester.runAsync(() async {
          radio = FieldTransport(candidate.id);
          radio.contactsReply = snapshot([
            contact(1, 'Synthetic ridge relay'),
            contact(2, 'Synthetic trail radio', role: 1),
          ]);
          session = MeshCoreFieldSession(transportFactory: (_) => radio);
          await session.connect(candidate);
        });
        addTearDown(() async {
          await session.disconnect();
          session.dispose();
        });
        final commands = radio.writes.length;

        if (Platform.environment['MESHHUB_GLASS_PREVIEWS'] != null) {
          await tester.runAsync(() async {
            final icons = FontLoader('MaterialIcons')
              ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
            await icons.load();
            for (final name in ['Ahem', 'Roboto']) {
              final loader = FontLoader(name)
                ..addFont(
                  File('/usr/share/fonts/liberation/LiberationSans-Regular.ttf')
                      .readAsBytes()
                      .then(ByteData.sublistView),
                );
              await loader.load();
            }
          });
        }
        final boundary = GlobalKey();
        await tester.pumpWidget(
          RepaintBoundary(
            key: boundary,
            child: MeshHubApp(fieldSession: session),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip('Theme'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Mesh Glass').last);
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip('Radio dashboard'));
        await tester.pumpAndSettle();
        expect(find.byType(RadioDashboard), findsOneWidget);
        expect(find.text('2 nodes'), findsOneWidget);
        expect(find.text('910.525 MHz'), findsOneWidget);
        expect(
          find.text('Battery telemetry is not exposed by this integration'),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('dashboard-desktop')),
          tester.getSize(find.byType(RadioDashboard)).width - 28 >= 840
              ? findsOneWidget
              : findsNothing,
        );
        await capture(tester, boundary, 'dashboard-${size.width.toInt()}');

        // A local advertisement updates the panel without a discovery/probe command.
        radio.incoming.add(contact(1, 'Synthetic ridge relay', code: 0x8a));
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(
          find.text('Browse nodes'),
          250,
          scrollable: find
              .descendant(
                of: find.byType(RadioDashboard),
                matching: find.byType(Scrollable),
              )
              .first,
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Browse nodes'));
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.text('Synthetic ridge relay'));
        await tester.tap(find.text('Synthetic ridge relay'));
        await tester.pumpAndSettle();
        expect(find.text('Signal unavailable'), findsOneWidget);
        expect(find.textContaining('Last heard by this app:'), findsOneWidget);
        expect(find.text('Reachability unknown'), findsOneWidget);
        expect(
          find.byKey(const ValueKey('nodes-desktop-split')),
          tester.getSize(find.byType(MeshCoreNodesView)).width >= 820
              ? findsOneWidget
              : findsNothing,
        );
        await capture(tester, boundary, 'nodes-${size.width.toInt()}');
        expect(radio.writes.length, commands);

        // A radio loss clears both the selected identity and its details.
        await tester.runAsync(() => session.disconnect());
        await tester.pumpAndSettle();
        expect(find.text('Signal unavailable'), findsNothing);
        expect(find.textContaining('Public key:'), findsNothing);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      },
    );
  }

  testWidgets('glass controls apply without replacing existing themes', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const MeshHubApp());
    await tester.tap(find.byTooltip('Theme'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mesh Glass').last);
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(NavigationRail),
        matching: find.text('Settings'),
      ),
    );
    await tester.pumpAndSettle();
    for (final name in ['Firesky', 'Ember Camo', 'Retro 82', 'Bliss']) {
      expect(find.text(name), findsOneWidget);
    }
    await tester.ensureVisible(find.text('Solid'));
    await tester.tap(find.text('Solid'));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<MeshGlassBackdrop>(find.byType(MeshGlassBackdrop))
          .background,
      GlassBackground.solid,
    );
    await tester.ensureVisible(find.text('Opaque panels'));
    await tester.tap(find.text('Opaque panels'));
    await tester.pumpAndSettle();
    expect(
      Theme.of(tester.element(find.byType(Scaffold).first)).cardTheme.color,
      MeshHubTheme.meshGlass.palette.panel,
    );
    await tester.tap(find.byTooltip('Theme'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bliss').last);
    await tester.pumpAndSettle();
    expect(find.byType(MeshGlassBackdrop), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
}
