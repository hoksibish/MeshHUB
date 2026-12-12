import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meshhub_domain/meshcore_repeater.dart';
import 'package:meshhub_flutter/field_session.dart';
import 'package:meshhub_flutter/meshcore_repeater_session.dart';
import 'package:meshhub_flutter/meshcore_repeater_screen.dart';
import 'package:meshhub_flutter/meshcore_nodes_view.dart';

import 'field_session_test.dart' show FieldTransport;
import 'meshcore_nodes_test.dart' show candidate, contact, snapshot;

final key = '01${'00' * 31}';
List<int> loginReply({int who = 1, int admin = 1}) => [
  0x85,
  admin,
  who,
  ...List.filled(5, 0),
];
List<int> cli(String text, {int who = 1}) => [
  16,
  0,
  0,
  0,
  who,
  ...List.filled(5, 0),
  0xff,
  1,
  1,
  0,
  0,
  0,
  ...utf8.encode(text),
];
// Companion 1.18.0 PUSH_CODE_STATUS_RESPONSE header and RepeaterStats.
List<int> statusReply({int who = 1}) {
  final data = ByteData(64)
    ..setUint8(0, 0x87)
    ..setUint8(2, who)
    ..setUint16(8, 4135, Endian.little)
    ..setInt16(14, -105, Endian.little)
    ..setUint32(28, 7260, Endian.little)
    ..setInt16(50, -14, Endian.little)
    ..setUint32(56, 81, Endian.little);
  return data.buffer.asUint8List();
}

const ack = [6, 0, 0, 0, 0, 0, 10, 0, 0, 0];

class RepeaterRadio extends FieldTransport {
  RepeaterRadio() : super(candidate.id) {
    contactsReply = snapshot([
      contact(1, 'Test relay'),
      contact(2, 'Person', role: 1),
    ]);
  }
  @override
  Future<void> writeFrame(List<int> frame) async {
    if (frame.first == 26) {
      writes.add(List.of(frame));
      incoming.add(ack);
      incoming.add(loginReply());
    } else if (frame.first == 27) {
      writes.add(List.of(frame));
      incoming.add(ack);
      incoming.add(statusReply());
    } else if (frame.first == 2 && frame[1] == 1) {
      writes.add(List.of(frame));
      incoming.add(ack);
      final tag = utf8.decode(frame.sublist(13)).substring(0, 3);
      incoming.add(cli('${tag}OK synthetic response'));
    } else {
      await super.writeFrame(frame);
    }
  }
}

void main() {
  test(
    'wire encoding validates full identity, bytes and isolated CLI type',
    () {
      expect(MeshCoreRepeaterCodec.login(key, 'abc'), [
        26,
        1,
        ...List.filled(31, 0),
        97,
        98,
        99,
      ]);
      expect(MeshCoreRepeaterCodec.login(key, '').length, 33);
      for (final value in ['a' * 16, 'é' * 8, 'bad\x00']) {
        expect(
          () => MeshCoreRepeaterCodec.login(key, value),
          throwsArgumentError,
        );
      }
      expect(() => MeshCoreRepeaterCodec.login('01', ''), throwsArgumentError);
      final frame = MeshCoreRepeaterCodec.command(key, '00|get name', 1);
      expect(frame.take(13), [2, 1, 0, 1, 0, 0, 0, 1, 0, 0, 0, 0, 0]);
      expect(utf8.decode(frame.sublist(13)), '00|get name');
      for (final value in ['', 'x' * 134, 'get name\nreboot', 'bad\x00']) {
        expect(
          () => MeshCoreRepeaterCodec.command(key, value, 1),
          throwsArgumentError,
        );
      }
      expect(MeshCoreRepeaterCodec.reply(cli('00|OK')).text, '00|OK');
      expect(() => MeshCoreRepeaterCodec.reply([16, 1]), throwsFormatException);
    },
  );

  test('local acceptance alone never authenticates; wrong identities and guest rejected', () async {
    final writes = <List<int>>[];
    final manager = MeshCoreRepeaterSession(
      send: (f) async {
        writes.add(f);
        return ack;
      },
      canUse: (_) => true,
      changed: () {},
      clock: DateTime.now,
    );
    final pending = manager.login(key, 'test');
    await Future<void>.delayed(Duration.zero);
    expect(manager.authenticated, false);
    expect(manager.status, contains('Accepted by companion'));
    manager.onFrame([0x85]);
    manager.onFrame(loginReply(who: 2));
    expect(manager.busy, true);
    await manager.login(key, 'duplicate');
    expect(writes.length, 1);
    manager.onFrame(loginReply(admin: 0));
    await pending;
    expect(manager.authenticated, false);
    expect(writes.single.skip(33), everyElement(0));
  });

  test(
    'timeout is uncertain, late login ignored and retry waits for reconnect',
    () async {
      var sends = 0;
      final manager = MeshCoreRepeaterSession(
        send: (_) async {
          sends++;
          return ack;
        },
        canUse: (_) => true,
        changed: () {},
        clock: DateTime.now,
        timeout: const Duration(milliseconds: 5),
      );
      await manager.login(key, 'test');
      expect(manager.needsReconnect, true);
      manager.onFrame(loginReply());
      expect(manager.authenticated, false);
      await manager.login(key, 'test');
      expect(sends, 1);
      manager.reset();
      expect(manager.available(key), true);
    },
  );

  test(
    'commands require confirmation, matching peer and matching request tag',
    () async {
      final writes = <List<int>>[];
      final manager = MeshCoreRepeaterSession(
        send: (f) async {
          writes.add(List.of(f));
          return ack;
        },
        canUse: (_) => true,
        changed: () {},
        clock: DateTime.now,
      );
      final loggingIn = manager.login(key, '');
      manager.onFrame(loginReply());
      await loggingIn;
      expect(manager.authorized(key), true);
      await expectLater(manager.command(key, 'reboot'), throwsStateError);
      final reading = manager.command(key, 'get name');
      manager.onFrame(cli('00|wrong', who: 2));
      manager.onFrame(cli('ff|old'));
      expect(manager.response, isNull);
      manager.onFrame(cli('00|Test relay'));
      await reading;
      expect(manager.response, 'Test relay');
      expect(manager.readingFor('get name')?.value, 'Test relay');
      final changing = manager.command(
        key,
        'set name New relay',
        confirmed: true,
      );
      manager.onFrame(cli('00|old response'));
      expect(manager.response, isNull);
      manager.onFrame(cli('01|OK'));
      await changing;
      expect(manager.response, 'OK');
      expect(manager.readingFor('get name')?.value, 'Test relay');
      expect(writes.length, 3);
      final pending = manager.command(key, 'ver');
      manager.reset();
      await pending;
      expect(manager.authenticated, false);
      expect(manager.response, isNull);
      expect(manager.readingFor('get name'), isNull);
    },
  );

  test('status refresh requires a matching remote status frame', () async {
    final now = DateTime.utc(2026, 12, 12);
    List<int>? sent;
    final manager = MeshCoreRepeaterSession(
      send: (frame) async {
        sent = List.of(frame);
        return ack;
      },
      canUse: (_) => true,
      changed: () {},
      clock: () => now,
    );
    await manager.readStatus(key);
    expect(sent, isNull);
    final login = manager.login(key, '');
    manager.onFrame(loginReply());
    await login;
    final refresh = manager.readStatus(key);
    await Future<void>.delayed(Duration.zero);
    expect(sent, [27, 1, ...List.filled(31, 0)]);
    expect(manager.companionAccepted, true);
    expect(manager.remoteStatusAt, isNull);
    manager.onFrame(statusReply(who: 2));
    manager.onFrame(statusReply().sublist(0, 63));
    expect(manager.remoteStatus, isNull);
    manager.onFrame([...statusReply(), 0, 0, 0, 0]);
    await refresh;
    expect(manager.remoteStatusAt, now);
    expect(manager.remoteStatus!.batteryMillivolts, 4135);
    expect(manager.remoteStatus!.lastRssi, -105);
    expect(manager.remoteStatus!.uptimeSeconds, 7260);
    expect(manager.remoteStatus!.lastSnr, -3.5);
    expect(manager.remoteStatus!.rxAirtimeSeconds, 81);
    manager.reset();
    expect(manager.remoteStatus, isNull);
    expect(manager.lastReplyAt, isNull);
  });

  test(
    'telemetry refresh decodes only matching repeater sensor frames',
    () async {
      final now = DateTime.utc(2026, 12, 12);
      List<int>? sent;
      final manager = MeshCoreRepeaterSession(
        send: (frame) async {
          sent = List.of(frame);
          return ack;
        },
        canUse: (_) => true,
        changed: () {},
        clock: () => now,
      );
      final login = manager.login(key, '');
      manager.onFrame(loginReply());
      await login;
      final reading = manager.readTelemetry(key);
      await Future<void>.delayed(Duration.zero);
      expect(sent, [39, 0, 0, 0, 1, ...List.filled(31, 0)]);
      final packet = [0x8b, 0, 1, ...List.filled(5, 0), 1, 0x67, 0xff, 0xe7];
      manager.onFrame(packet.sublist(0, 11));
      expect(manager.telemetry, isNull);
      manager.onFrame([...packet, ...List.filled(8, 0)]);
      await reading;
      expect(manager.telemetry!.readings, {
        'Temperature · channel 1': '-2.5 °C',
      });
      expect(manager.telemetryAt, now);
    },
  );

  test('session integrates replies without chat/history and enforces stored repeater roles', () async {
    final radio = RepeaterRadio();
    final session = MeshCoreFieldSession(transportFactory: (_) => radio);
    await session.connect(candidate);
    expect(session.repeater.available(session.contacts.last.publicKey), false);
    await session.repeater.login(key, 'synthetic');
    expect(session.repeater.authenticated, true);
    await session.repeater.command(key, 'ver');
    expect(session.repeater.response, 'OK synthetic response');
    expect(session.messages, isEmpty);
    expect(session.receiveCount, 0);
    expect(session.rejectedFrames, 0);
    radio.incoming.add(contact(3, 'Advertisement', code: 0x8a));
    expect(session.repeater.available(session.contacts.last.publicKey), false);
    await session.disconnect();
    expect(session.repeater.publicKey, isNull);
    expect(session.repeater.response, isNull);
    session.dispose();
  });

  for (final size in [const Size(1200, 900), const Size(390, 844)]) {
    testWidgets('repeater screen login and confirmation at ${size.width}', (
      tester,
    ) async {
      late RepeaterRadio radio;
      late MeshCoreFieldSession session;
      await tester.runAsync(() async {
        radio = RepeaterRadio();
        session = MeshCoreFieldSession(transportFactory: (_) => radio);
        await session.connect(candidate);
      });
      addTearDown(() async {
        await session.disconnect();
        session.dispose();
      });
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: MeshCoreNodesView(session: session, onRadioDetails: () {}),
          ),
        ),
      );
      await tester.tap(find.text('Test relay'));
      await tester.pumpAndSettle();
      await Scrollable.ensureVisible(
        tester.element(find.text('Manage repeater')),
        alignment: 0.5,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Manage repeater'));
      await tester.pumpAndSettle();
      expect(find.byType(MeshCoreRepeaterScreen), findsOneWidget);
      // Merely opening management sends no RF requests.
      expect(radio.writes.where((f) => f.first == 26 || f.first == 2), isEmpty);
      await tester.ensureVisible(find.byType(TextField).at(0));
      await tester.enterText(find.byType(TextField).at(0), 'synthetic');
      await tester.ensureVisible(find.text('Log in over mesh'));
      await tester.runAsync(() async {
        await tester.tap(find.text('Log in over mesh'));
        await Future<void>.delayed(Duration.zero);
      });
      await tester.pumpAndSettle();
      expect(find.text('Admin verified'), findsOneWidget);
      expect(
        tester.widget<TextField>(find.byType(TextField).at(0)).controller!.text,
        isEmpty,
      );
      expect(find.byType(ExpansionTile), findsNothing);
      expect(
        find.text('${(4135 / 1000).toStringAsFixed(2)} V'),
        findsOneWidget,
      );
      expect(
        tester.widget<TextField>(find.byType(TextField).at(1)).obscureText,
        isFalse,
      );
      await tester.ensureVisible(find.text('Advanced repeater command'));
      await tester.enterText(
        find.byType(TextField).at(1),
        'set name New relay',
      );
      await tester.ensureVisible(find.text('Review command'));
      await tester.tap(find.text('Review command'));
      await tester.pumpAndSettle();
      expect(find.text('Send remote command?'), findsOneWidget);
      expect(radio.writes.where((f) => f.first == 2), isEmpty);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(radio.writes.where((f) => f.first == 2), isEmpty);
      await tester.tap(find.text('Review command'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Send to repeater'));
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      // The dialog continuation and transport callbacks span fake/real zones.
      await tester.pump(const Duration(milliseconds: 300));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pumpAndSettle();
      expect(radio.writes.where((f) => f.first == 2).length, 1);
      expect(session.messages, isEmpty);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });
  }
}
