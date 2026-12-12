import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meshhub_flutter/field_session.dart';
import 'package:meshhub_flutter/meshcore_tcp_transport.dart';
import 'package:meshhub_flutter/meshtastic_session.dart';
import 'package:meshhub_flutter/meshtastic_tcp.dart';
import 'package:meshhub_flutter/radio_network_connect.dart';
import 'package:meshhub_flutter/radio_tcp.dart';

import 'field_session_test.dart' show FieldFakeTimer;
import 'meshcore_repeater_test.dart' show RepeaterRadio, key;
import 'meshtastic_connection_test.dart' show messageField, uintField;

class LoopbackRadio {
  LoopbackRadio(this.meshCore);
  final bool meshCore;
  late ServerSocket server;
  final sockets = <Socket>[];
  final frames = <List<int>>[];
  final subscriptions = <StreamSubscription<dynamic>>[];
  final companions = <RepeaterRadio>[];
  bool respond = true;
  bool completeNonce = true;
  bool holdSend = false;
  RadioTcpEndpoint get endpoint => RadioTcpEndpoint('127.0.0.1', server.port);

  Future<void> start() async {
    server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    subscriptions.add(
      server.listen((socket) {
        sockets.add(socket);
        socket.setOption(SocketOption.tcpNoDelay, true);
        final input = meshCore
            ? RadioTcpFraming.meshCore(incoming: false)
            : RadioTcpFraming.meshtastic();
        final output = meshCore
            ? RadioTcpFraming.meshCore()
            : RadioTcpFraming.meshtastic();
        final companion = RepeaterRadio();
        companions.add(companion);
        unawaited(companion.open());
        void send(List<int> frame) {
          final wire = output.encode(frame);
          // Deliberately split the header. The client must not assume TCP packets
          // correspond to protocol frames; subsequent frames may also coalesce.
          socket.add(wire.sublist(0, 1));
          socket.add(wire.sublist(1));
        }

        subscriptions.add(companion.incoming.stream.listen(send));
        subscriptions.add(
          socket.listen((chunk) {
            input.add(chunk, (frame) {
              frames.add(frame);
              if (!respond || (holdSend && frame.first == 3)) return;
              if (meshCore) {
                unawaited(companion.writeFrame(frame));
              } else {
                send(messageField(3, uintField(1, 42)));
                send([
                  0x38,
                  frame[1] ^ (completeNonce ? 0 : 1),
                  ...frame.skip(2),
                ]);
              }
            });
          }, onError: (Object _) {}),
        );
      }),
    );
  }

  Future<void> close() async {
    for (final socket in sockets) {
      socket.destroy();
    }
    for (final subscription in subscriptions) {
      await subscription.cancel();
    }
    for (final companion in companions) {
      await companion.close();
      await companion.incoming.close();
      await companion.states.close();
    }
    await server.close();
  }
}

Future<void> until(bool Function() predicate) async {
  final deadline = DateTime.now().add(const Duration(seconds: 3));
  while (!predicate()) {
    if (DateTime.now().isAfter(deadline)) {
      throw TimeoutException('Synthetic condition not reached');
    }
    await Future<void>.delayed(const Duration(milliseconds: 5));
  }
}

void main() {
  test('endpoint validation supports IP, IPv6 and hostnames without URLs', () {
    expect(RadioTcpEndpoint(' radio.local ', 5000).host, 'radio.local');
    expect(RadioTcpEndpoint('::1', 4403).display, '[::1]:4403');
    for (final host in [
      '',
      'http://node',
      'node/path',
      'user@node',
      'bad host',
    ]) {
      expect(() => RadioTcpEndpoint(host, 5000), throwsArgumentError);
    }
    for (final port in [0, -1, 65536]) {
      expect(() => RadioTcpEndpoint('localhost', port), throwsArgumentError);
    }
  });

  test('protocols use distinct headers and endian rules', () {
    expect(RadioTcpFraming.meshCore(incoming: false).encode([1, 2]), [
      0x3c,
      2,
      0,
      1,
      2,
    ]);
    expect(RadioTcpFraming.meshCore().encode([5]), [0x3e, 1, 0, 5]);
    final wire = RadioTcpFraming.meshtastic().encode(List.filled(258, 7));
    expect(wire.take(4), [0x94, 0xc3, 1, 2]);
  });

  for (final core in [true, false]) {
    test(
      'incremental ${core ? 'MeshCore' : 'Meshtastic'} framing handles every split and merged frames',
      () {
        RadioTcpFraming framing() =>
            core ? RadioTcpFraming.meshCore() : RadioTcpFraming.meshtastic();
        final first = framing().encode([1, 2, 3]);
        final second = framing().encode([4, 5]);
        final bytes = [...first, ...second];
        for (var split = 0; split <= bytes.length; split++) {
          final parser = framing();
          final frames = <List<int>>[];
          parser.add(bytes.sublist(0, split), frames.add);
          parser.add(bytes.sublist(split), frames.add);
          expect(frames, [
            [1, 2, 3],
            [4, 5],
          ]);
        }
        final parser = framing();
        final frames = <List<int>>[];
        parser.add([0, 0, ...first.take(1)], frames.add);
        expect(frames, isEmpty);
        parser.add(first.skip(1).toList(), frames.add);
        expect(frames.single, [1, 2, 3]);
        expect(
          () => framing().encode(List.filled(core ? 177 : 513, 1)),
          throwsArgumentError,
        );
        expect(
          () =>
              framing().add(core ? [0x3e, 177, 0] : [0x94, 0xc3, 2, 1], (_) {}),
          throwsFormatException,
        );
        expect(
          () => framing().add(core ? [0x3e, 0, 0] : [0x94, 0xc3, 0, 0], (_) {}),
          throwsFormatException,
        );
      },
    );
  }

  test('MeshCore TCP verifies handshake, supports repeater tools and reconnects without replay', () async {
    final server = LoopbackRadio(true);
    await server.start();
    void Function()? retry;
    final session = MeshCoreFieldSession(
      scan: (_) => throw StateError('Bluetooth must not be used'),
      allowPairing: true,
      scheduleRetry: (_, callback) {
        retry = callback;
        return FieldFakeTimer();
      },
    );
    addTearDown(() async {
      await session.disconnect();
      session.dispose();
      await server.close();
    });
    await session.connectNetwork(server.endpoint);
    expect(session.connected, true);
    expect(session.paired, false);
    expect(session.awaitingPairingPin, false);
    expect(session.transportLabel, 'Wi-Fi / TCP');
    expect(session.deviceInfo!.version, 'v1.18.0');
    expect(session.contacts.length, 2);
    await session.repeater.login(key, 'synthetic');
    await session.repeater.command(key, 'get name');
    expect(session.repeater.response, 'OK synthetic response');
    expect(session.messages, isEmpty);
    await session.sendChannel(channel: 0, text: 'synthetic', verified: true);
    expect(session.sendCount, 1);
    server.sockets.single.destroy();
    await until(() => retry != null);
    expect(session.connected, false);
    retry!();
    await until(() => session.connected && session.contactsLoaded);
    expect(session.selected!.endpoint!.id, server.endpoint.id);
    expect(server.frames.where((f) => f.first == 3).length, 1);
    expect(server.frames.where((f) => f.first == 26).length, 1);
    expect(session.repeater.authenticated, false);
  });

  test(
    'MeshCore TCP uncertain send and handshake failure never replay',
    () async {
      final server = LoopbackRadio(true)..holdSend = true;
      await server.start();
      final session = MeshCoreFieldSession(
        responseTimeout: const Duration(milliseconds: 200),
      );
      addTearDown(() async {
        await session.disconnect();
        session.dispose();
        await server.close();
      });
      await session.connectNetwork(server.endpoint);
      expect(session.connected, true);
      await expectLater(
        session.sendChannel(channel: 0, text: 'synthetic', verified: true),
        throwsA(isA<TimeoutException>()),
      );
      expect(session.uncertainSendCount, 1);
      await session.disconnect();
      server.respond = false;
      await session.connectNetwork(server.endpoint);
      expect(session.connected, false);
      expect(session.error, contains('Wi-Fi connection failed'));
      expect(server.frames.where((f) => f.first == 3).length, 1);
    },
  );

  test(
    'Meshtastic TCP verifies nonce with config-only request and handles EOF',
    () async {
      final server = LoopbackRadio(false);
      await server.start();
      final session = MeshtasticSession(
        scan: (_) => throw StateError('No BLE scan'),
      );
      addTearDown(() async {
        await session.disconnect();
        session.dispose();
        await server.close();
      });
      await session.connectNetwork(server.endpoint);
      expect(session.connected, true);
      expect(session.nodeNumber, 42);
      expect(session.transportLabel, 'Wi-Fi / TCP');
      expect(session.awaitingPin, false);
      expect(server.frames.single.first, 0x18);
      server.sockets.single.destroy();
      await until(() => !session.connected);
      expect(session.error, contains('link lost'));
      expect(server.frames.length, 1);
    },
  );

  test('Meshtastic TCP refuses chat/config writes and mismatched nonce cannot connect', () async {
    final server = LoopbackRadio(false)..completeNonce = false;
    await server.start();
    final link = MeshtasticTcpLink(server.endpoint);
    await link.open(
      server.endpoint.id,
      () => throw StateError('No PIN'),
      () {},
    );
    for (final bytes in [
      [1, 2],
      [0x18, 128],
      [0x18, 256],
    ]) {
      await expectLater(link.writeConfigRequest(bytes), throwsArgumentError);
    }
    expect(server.frames, isEmpty);
    await link.close();
    final session = MeshtasticSession(
      handshakeTimeout: const Duration(milliseconds: 40),
    );
    addTearDown(() async {
      await session.disconnect();
      session.dispose();
      await server.close();
    });
    await session.connectNetwork(server.endpoint);
    expect(session.connected, false);
    expect(session.error, contains('Wi-Fi connection failed'));
    expect(server.frames.length, 1);
  });

  test('TCP cancellation cannot leave a usable late connection', () async {
    final server = LoopbackRadio(true);
    await server.start();
    final link = MeshCoreTcpTransport(server.endpoint);
    final opening = link.open();
    final expected = expectLater(opening, throwsStateError);
    await link.close();
    await expected;
    expect(link.ready, false);
    await expectLater(link.writeFrame([1]), throwsStateError);
    await server.close();
  });

  for (final width in [390.0, 1200.0]) {
    testWidgets(
      'network form validates and passes explicit endpoint at $width',
      (tester) async {
        tester.view.physicalSize = Size(width, 844);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        RadioTcpEndpoint? selected;
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: ListView(
                children: [
                  RadioNetworkConnect(
                    protocol: 'MeshCore',
                    defaultPort: 5000,
                    enabled: true,
                    onConnect: (endpoint) async {
                      selected = endpoint;
                    },
                  ),
                ],
              ),
            ),
          ),
        );
        await tester.tap(find.text('Connect MeshCore over Wi-Fi'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Connect MeshCore via Wi-Fi'));
        await tester.pumpAndSettle();
        expect(selected, isNull);
        expect(find.textContaining('Enter a hostname'), findsOneWidget);
        await tester.enterText(
          find.byKey(const ValueKey('MeshCore-network-host')),
          'radio.local',
        );
        await tester.tap(find.text('Connect MeshCore via Wi-Fi'));
        await tester.pumpAndSettle();
        expect(selected!.host, 'radio.local');
        expect(selected!.port, 5000);
        expect(tester.takeException(), isNull);
      },
    );
  }
}
