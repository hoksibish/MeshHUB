import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meshhub_domain/meshhub_domain.dart';
import 'package:meshhub_domain/meshcore_protocol.dart';
import 'package:meshhub_flutter/field_session.dart';
import 'package:meshhub_flutter/linux_meshcore_ble.dart';
import 'package:meshhub_flutter/main.dart';
import 'package:meshhub_flutter/meshcore_ble_transport.dart';

class ChannelRadio extends MeshCoreBleTransport {
  ChannelRadio() : super(selectedId: 'fixture-radio');

  final incoming = StreamController<List<int>>.broadcast(sync: true);
  final states = StreamController<bool>.broadcast(sync: true);
  final writes = <List<int>>[];
  bool online = false;

  @override
  bool get ready => online;
  @override
  Stream<bool> get readiness => states.stream;
  @override
  Stream<List<int>> get frames => incoming.stream;

  @override
  Future<void> open() async {
    online = true;
    states.add(true);
  }

  @override
  Future<void> close() async {
    online = false;
    states.add(false);
  }

  @override
  Future<void> writeFrame(List<int> command) async {
    writes.add(List.of(command));
    if (command.first == 1) {
      final info = List<int>.filled(58, 0)..[0] = 5;
      info[4] = 1;
      info.setRange(48, 52, [189, 228, 13, 0]);
      info.setRange(52, 56, [36, 244, 0, 0]);
      info[56] = 7;
      info[57] = 5;
      incoming.add(info);
    } else if (command.first == 22) {
      final info = List<int>.filled(80, 0)..[0] = 13;
      info[1] = 14;
      info[3] = 3;
      incoming.add(info);
    } else if (command.first == 4) {
      incoming.add([2, 0, 0, 0, 0]);
      incoming.add([4, 0, 0, 0, 0]);
    } else if (command.first == 31) {
      final name = switch (command[1]) {
        0 => 'Public',
        2 => 'Trail',
        _ => '',
      };
      final data = List<int>.filled(50, 0)
        ..[0] = 18
        ..[1] = command[1];
      data.setRange(2, 2 + name.length, name.codeUnits);
      if (name.isNotEmpty) data[34] = 0x71;
      incoming.add(data);
    } else if (command.first == 3) {
      incoming.add([0]);
    }
  }

  void receive({required int channel, required String text}) {
    incoming.add([17, 4, 0, 0, channel, 0, 0, 1, 0, 0, 0, ...text.codeUnits]);
  }
}

/// UI harness: exercise the composer without a fake-async BLE timeout.
/// Other tests continue through the real session send path.
class ChannelUiSession extends MeshCoreFieldSession {
  ChannelUiSession({required super.transportFactory});

  bool interceptChannelSend = false;
  int sendRequests = 0;
  int? requestedSlot;
  String? requestedText;
  bool? requestedVerified;

  @override
  Future<MeshCoreLocalSendResult> sendChannel({
    required int channel,
    required String text,
    required bool verified,
  }) async {
    if (!interceptChannelSend) {
      return super.sendChannel(
        channel: channel,
        text: text,
        verified: verified,
      );
    }
    sendRequests++;
    requestedSlot = channel;
    requestedText = text;
    requestedVerified = verified;
    sendCount++;
    messages.add(
      RadioMessage(
        id: 'ui-accepted-$sendCount',
        conversationId: 'meshcore-channel-$channel',
        protocol: MeshProtocol.meshCore,
        sender: 'You · local radio',
        text: text,
        isSimulated: false,
        isOutgoing: true,
        deliveryState: MessageDeliveryState.acceptedByLocalRadio,
      ),
    );
    notifyListeners();
    return MeshCoreLocalSendResult.acceptedByRadio;
  }
}

/// Tap the Channels destination, not the identically named page heading.
Future<void> openChannels(WidgetTester tester) async {
  final navigation = find.byType(NavigationRail).evaluate().isNotEmpty
      ? find.byType(NavigationRail)
      : find.byType(NavigationBar);
  final destination = find.descendant(
    of: navigation,
    matching: find.text('Channels'),
  );
  expect(destination, findsOneWidget);
  await tester.tap(destination);
  await tester.pumpAndSettle();
}

void main() {
  const candidate = MeshCoreBleCandidate(
    'fixture-radio',
    'Synthetic radio',
    MeshCoreCandidateAssessment.serviceUuidKnown,
    true,
  );
  late ChannelRadio radio;
  late ChannelUiSession session;
  setUp(() async {
    radio = ChannelRadio();
    session = ChannelUiSession(transportFactory: (_) => radio);
    await session.connect(candidate);
    await session.refreshChannels();
  });
  tearDown(() async {
    await session.disconnect();
    session.dispose();
  });

  testWidgets(
    'shows only radio-configured channels, opens a live channel feed',
    (tester) async {
      tester.view.physicalSize = const Size(1200, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(MeshHubApp(fieldSession: session));
      await tester.pumpAndSettle();
      await openChannels(tester);
      await tester.pumpAndSettle();
      expect(find.text('Public'), findsOneWidget);
      expect(find.text('Trail'), findsOneWidget);
      expect(find.text('Unused'), findsNothing);
      expect(find.textContaining('0x71'), findsNothing);

      await tester.tap(find.text('Trail'));
      await tester.pumpAndSettle();
      expect(find.text('Trail'), findsWidgets);
      expect(find.text('Radio connected'), findsOneWidget);
      expect(
        find.textContaining('cannot verify repeater coverage'),
        findsOneWidget,
      );
      expect(find.textContaining('slot 2'), findsWidgets);
      radio.receive(channel: 2, text: 'Peer hello');
      await tester.pump();
      expect(find.text('Peer hello'), findsOneWidget);
      expect(find.textContaining('sender unverified'), findsOneWidget);
      expect(find.textContaining('LIVE · received'), findsOneWidget);
    },
  );

  testWidgets('compact phone layout opens channel with a docked composer', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(MeshHubApp(fieldSession: session));
    await tester.pumpAndSettle();
    await openChannels(tester);
    await tester.pumpAndSettle();
    expect(find.text('Trail'), findsOneWidget);
    await tester.tap(find.text('Trail'));
    await tester.pumpAndSettle();
    expect(find.text('Send'), findsOneWidget);
    expect(find.byTooltip('All channels'), findsOneWidget);
    await tester.tap(find.byTooltip('All channels'));
    await tester.pumpAndSettle();
    expect(find.text('Trail'), findsOneWidget);
  });

  testWidgets(
    'inline Send starts a verified channel operation without a checkbox',
    (tester) async {
      session.interceptChannelSend = true;
      tester.view.physicalSize = const Size(1200, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(MeshHubApp(fieldSession: session));
      await tester.pumpAndSettle();
      await openChannels(tester);
      await tester.tap(find.text('Trail'));
      await tester.pumpAndSettle();

      final send = find.text('Send');
      expect(find.textContaining('I verified RF region'), findsNothing);
      expect(find.text('RF settings & send confirmation'), findsNothing);
      await tester.enterText(find.byType(TextField).last, 'Test post');
      await tester.ensureVisible(send);
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<FilledButton>(
              find
                  .ancestor(of: send, matching: find.byType(FilledButton))
                  .first,
            )
            .onPressed,
        isNotNull,
      );
      await tester.tap(send);
      await tester.pumpAndSettle();

      expect(session.sendRequests, 1);
      expect(session.requestedSlot, 2);
      expect(session.requestedText, 'Test post');
      expect(session.requestedVerified, isTrue);
      expect(radio.writes.where((w) => w.first == 3), isEmpty);
      expect(session.messages.single.isOutgoing, isTrue);
      expect(
        session.messages.single.deliveryState,
        MessageDeliveryState.acceptedByLocalRadio,
      );
      expect(find.text('Test post'), findsOneWidget);
      expect(find.textContaining('peer delivery unverified'), findsOneWidget);
    },
  );

  testWidgets('accepted outgoing channel post labels delivery as unverified', (
    tester,
  ) async {
    session.messages.add(
      const RadioMessage(
        id: 'accepted-fixture',
        conversationId: 'meshcore-channel-2',
        protocol: MeshProtocol.meshCore,
        sender: 'You · local radio',
        text: 'Accepted post',
        isSimulated: false,
        isOutgoing: true,
        deliveryState: MessageDeliveryState.acceptedByLocalRadio,
      ),
    );
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(MeshHubApp(fieldSession: session));
    await tester.pumpAndSettle();
    await openChannels(tester);
    await tester.tap(find.text('Trail'));
    await tester.pumpAndSettle();

    expect(find.text('Accepted post'), findsOneWidget);
    expect(find.textContaining('peer delivery unverified'), findsOneWidget);
  });

  testWidgets('rejected channel text leaves the draft and reports an error', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(MeshHubApp(fieldSession: session));
    await tester.pumpAndSettle();
    await openChannels(tester);
    await tester.tap(find.text('Trail'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'é' * 67);
    final send = find.text('Send');
    await tester.ensureVisible(send);
    expect(
      tester
          .widget<FilledButton>(
            find.ancestor(of: send, matching: find.byType(FilledButton)).first,
          )
          .onPressed,
      isNotNull,
    );
    await tester.tap(send);
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('Send rejected or uncertain'), findsOneWidget);
    expect(radio.writes.where((w) => w.first == 3), isEmpty);
    expect(find.text('é' * 67), findsOneWidget);
  });
}
