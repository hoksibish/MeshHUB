import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meshhub_flutter/field_session.dart';
import 'package:meshhub_flutter/linux_meshcore_ble.dart';
import 'package:meshhub_flutter/meshcore_nodes_view.dart';

import 'field_session_test.dart' show FieldTransport;

const candidate = MeshCoreBleCandidate(
  'synthetic-nodes',
  'Synthetic radio',
  MeshCoreCandidateAssessment.serviceUuidKnown,
  true,
);

List<int> contact(int key, String name, {int role = 2, int code = 3}) {
  final frame = List<int>.filled(148, 0)
    ..[0] = code
    ..[1] = key
    ..[33] = role;
  final bytes = utf8.encode(name);
  frame.setRange(100, 100 + bytes.length, bytes);
  frame.setRange(132, 136, [1, 2, 3, 4]);
  return frame;
}

List<List<int>> snapshot(List<List<int>> entries) => [
  [2, entries.length, 0, 0, 0],
  ...entries,
  [4, 0, 0, 0, 0],
];

class HeldContactsRadio extends FieldTransport {
  HeldContactsRadio() : super(candidate.id);
  bool holdContacts = false;
  final started = Completer<void>();
  @override
  Future<void> writeFrame(List<int> frame) async {
    if (frame.first == 4 && holdContacts) {
      writes.add(List.of(frame));
      if (!started.isCompleted) started.complete();
      return;
    }
    return super.writeFrame(frame);
  }
}

void main() {
  late HeldContactsRadio radio;
  late MeshCoreFieldSession session;
  setUp(() {
    radio = HeldContactsRadio();
    session = MeshCoreFieldSession(
      transportFactory: (_) => radio,
      contactsTimeout: const Duration(milliseconds: 80),
      clock: () => DateTime.utc(2026, 11, 28, 12),
    );
  });
  tearDown(() async {
    await session.disconnect();
    session.dispose();
  });

  test('connect loads local contacts, classifies repeaters and clears on disconnect', () async {
    radio.contactsReply = snapshot([
      contact(1, 'Relay'),
      contact(2, 'Alice', role: 1),
    ]);
    await session.connect(candidate);
    expect(session.contacts.map((c) => c.role), ['Repeater', 'Companion']);
    expect(session.contactsLoaded, isTrue);
    expect(session.contactsError, isNull);
    expect(session.contactHeardAt(session.contacts.first.publicKey), isNull);
    expect(
      session.contacts.every((c) => session.contactIsStored(c.publicKey)),
      isTrue,
    );
    expect(
      radio.writes.where((f) => ![1, 22, 31, 4].contains(f.first)),
      isEmpty,
    );
    expect(() => session.contacts.clear(), throwsUnsupportedError);
    await session.disconnect();
    expect(session.contacts, isEmpty);
    expect(session.contactsLoaded, isFalse);
  });

  test(
    'advertisement pushes merge full identities and record local observation',
    () async {
      radio.contactsReply = snapshot([contact(1, 'Old name')]);
      await session.connect(candidate);
      radio.incoming.add(contact(1, 'Renamed relay', code: 0x8a));
      radio.incoming.add(contact(2, 'New relay', code: 0x8a));
      radio.incoming.add(contact(2, 'New relay', code: 0x8a));
      expect(session.contacts.map((c) => c.name), [
        'Renamed relay',
        'New relay',
      ]);
      final key = session.contacts.last.publicKey;
      expect(session.contactHeardAt(key), DateTime.utc(2026, 11, 28, 12));
      expect(session.contactIsStored(key), isFalse);
      radio.incoming.add([0x8f, 2, ...List.filled(31, 0)]);
      expect(session.contacts.single.name, 'Renamed relay');
      radio.incoming.add([0x90]);
      expect(session.contactsNotice, contains('full'));
      radio.incoming.add([0x8a, 1]);
      expect(session.rejectedFrames, 1);
    },
  );

  test(
    'partial lists remain hidden and serialize ahead of channel reads',
    () async {
      await session.connect(candidate);
      radio.holdContacts = true;
      final reading = session.refreshContacts();
      await radio.started.future;
      radio.incoming.add([2, 1, 0, 0, 0]);
      radio.incoming.add(contact(1, 'Relay'));
      expect(session.contacts, isEmpty);
      final before = radio.writes.length;
      final channels = session.refreshChannels();
      await Future<void>.delayed(Duration.zero);
      expect(radio.writes.length, before);
      radio.incoming.add([4, 0, 0, 0, 0]);
      await reading;
      await channels;
      expect(session.contacts.single.name, 'Relay');
      expect(session.contactsLoading, isFalse);
    },
  );

  test(
    'malformed complete lists preserve old entries and support retry',
    () async {
      radio.contactsReply = snapshot([contact(1, 'Saved relay')]);
      await session.connect(candidate);
      for (final bad in [
        snapshot([
          [3, 1],
        ]),
        [
          [2, 2, 0, 0, 0],
          contact(1, 'Duplicate'),
          contact(1, 'Duplicate'),
          [4, 0, 0, 0, 0],
        ],
        [
          [2, 2, 0, 0, 0],
          contact(1, 'Short list'),
          [4, 0, 0, 0, 0],
        ],
        [
          [2, 255, 255, 255, 255],
          [4, 0, 0, 0, 0],
        ],
      ]) {
        radio.contactsReply = bad;
        await session.refreshContacts();
        expect(session.contacts.single.name, 'Saved relay');
        expect(session.contactsError, contains('incomplete'));
        expect(session.connected, isTrue);
      }
      radio.contactsReply = snapshot([]);
      await session.refreshContacts();
      expect(session.contacts, isEmpty);
      expect(session.contactsError, isNull);
    },
  );

  test('timeout requires reconnect and ignores late list records', () async {
    radio.holdContacts = true;
    await session.connect(candidate);
    expect(session.contactsError, contains('Reconnect'));
    expect(session.canRefreshContacts, isFalse);
    final before = radio.writes.length;
    radio.incoming.add([2, 1, 0, 0, 0]);
    radio.incoming.add(contact(1, 'Late relay'));
    radio.incoming.add([4, 0, 0, 0, 0]);
    await session.refreshContacts();
    expect(radio.writes.length, before);
    expect(session.contacts, isEmpty);
    radio.holdContacts = false;
    radio.contactsReply = snapshot([contact(2, 'Fresh relay')]);
    await session.connect(candidate);
    expect(session.contacts.single.name, 'Fresh relay');
  });

  test(
    'disconnect aborts list read and late frames cannot repopulate nodes',
    () async {
      await session.connect(candidate);
      radio.holdContacts = true;
      final reading = session.refreshContacts();
      await radio.started.future;
      await session.disconnect();
      radio.incoming.add(contact(1, 'Late', code: 0x8a));
      await reading;
      expect(session.contactsLoading, isFalse);
      expect(session.contacts, isEmpty);
      expect(session.contactsError, isNull);
    },
  );

  test(
    'deletion during a snapshot cannot resurrect a removed contact',
    () async {
      await session.connect(candidate);
      radio.holdContacts = true;
      final reading = session.refreshContacts();
      await radio.started.future;
      radio.incoming.add([2, 1, 0, 0, 0]);
      radio.incoming.add(contact(1, 'Removed relay'));
      radio.incoming.add([0x8f, 1, ...List.filled(31, 0)]);
      radio.incoming.add([4, 0, 0, 0, 0]);
      await reading;
      expect(session.contacts, isEmpty);
      expect(session.contactsError, isNull);
    },
  );

  test(
    'key-only advertisements refresh once and retain local heard time',
    () async {
      radio.contactsReply = snapshot([contact(1, 'Relay')]);
      await session.connect(candidate);
      radio.contactsReply = snapshot([contact(1, 'Updated relay')]);
      final before = radio.writes.where((f) => f.first == 4).length;
      radio.incoming.add([0x80, 1, ...List.filled(31, 0)]);
      radio.incoming.add([0x80, 1, ...List.filled(31, 0)]);
      await Future<void>.delayed(const Duration(milliseconds: 800));
      expect(radio.writes.where((f) => f.first == 4).length, before + 1);
      expect(session.contacts.single.name, 'Updated relay');
      expect(
        session.contactHeardAt(session.contacts.single.publicKey),
        DateTime.utc(2026, 11, 28, 12),
      );
      expect(
        radio.writes.where((f) => f.first == 2 || f.first == 3 || f.first == 7),
        isEmpty,
      );
    },
  );

  test(
    'live updates win over an in-flight snapshot even when remote clocks match',
    () async {
      await session.connect(candidate);
      radio.holdContacts = true;
      final reading = session.refreshContacts();
      await radio.started.future;
      radio.incoming.add([2, 1, 0, 0, 0]);
      radio.incoming.add(contact(1, 'Old name'));
      radio.incoming.add(contact(1, 'Live name', code: 0x8a));
      radio.incoming.add([4, 0, 0, 0, 0]);
      await reading;
      expect(session.contacts.single.name, 'Live name');
      radio.holdContacts = false;
      radio.contactsReply = snapshot([contact(1, 'Refreshed name')]);
      await session.refreshContacts();
      expect(session.contacts.single.name, 'Refreshed name');
    },
  );

  for (final size in [const Size(1200, 900), const Size(390, 844)]) {
    testWidgets('node list filters and renders at ${size.width}', (
      tester,
    ) async {
      radio.contactsReply = snapshot([
        contact(1, 'Relay A'),
        contact(2, 'Alice', role: 1),
      ]);
      await tester.runAsync(() => session.connect(candidate));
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
      await tester.pumpAndSettle();
      expect(find.text('2 nodes · 1 repeaters'), findsOneWidget);
      expect(find.text('Relay A'), findsOneWidget);
      expect(find.text('Alice'), findsOneWidget);
      await tester.tap(find.text('Repeaters only'));
      await tester.pumpAndSettle();
      expect(find.text('Alice'), findsNothing);
      await tester.tap(find.text('Relay A'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Advertised time (node clock, UTC)'),
        findsOneWidget,
      );
      expect(
        find.text('Last heard by this app: Not observed this session'),
        findsOneWidget,
      );
      await tester.enterText(find.byType(TextField), 'missing');
      await tester.pumpAndSettle();
      expect(
        find.text('No nodes match your search or filter.'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });
  }
}
