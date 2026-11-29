import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:meshhub_domain/meshcore_protocol.dart';

List<int> contactFrame({int code = 3, int type = 2}) {
  final frame = List<int>.filled(148, 0)..[0] = code;
  frame[1] = 7;
  frame[33] = type;
  frame.setRange(100, 107, utf8.encode('Relay A'));
  frame.setRange(132, 136, [0x78, 0x56, 0x34, 0x12]);
  return frame;
}

void main() {
  test(
    'contact read is local and parses names, roles and remote timestamp',
    () {
      expect(MeshCoreCompanionCodec.getContacts(), [4]);
      for (final code in [3, 0x8a]) {
        final contact = MeshCoreCompanionCodec.parseContact(
          contactFrame(code: code),
        );
        expect(contact.name, 'Relay A');
        expect(contact.isRepeater, isTrue);
        expect(contact.role, 'Repeater');
        expect(contact.publicKey, '07${'00' * 31}');
        expect(contact.advertisedAtSeconds, 0x12345678);
        expect(contact.toString(), isNot(contains('Relay A')));
        expect(contact.toString(), isNot(contains(contact.publicKey)));
      }
      expect(
        MeshCoreCompanionCodec.parseContact(contactFrame(type: 1)).role,
        'Companion',
      );
      expect(
        MeshCoreCompanionCodec.parseContact(contactFrame(type: 99)).role,
        'Unknown type (99)',
      );
    },
  );

  test('contact names respect NUL termination and UTF-8', () {
    final frame = contactFrame();
    final name = utf8.encode('Relé');
    frame.setRange(100, 132, List.filled(32, 0xff));
    frame.setRange(100, 100 + name.length, name);
    frame[100 + name.length] = 0;
    expect(MeshCoreCompanionCodec.parseContact(frame).name, 'Relé');
  });

  test(
    'positions decode signed microdegrees without inventing missing/polar pins',
    () {
      for (final pair in [
        [48.8584, 2.2945],
        [-33.856784, 151.215297],
        [0.0, -78.5],
        [51.5, 0.0],
      ]) {
        final frame = contactFrame();
        final data = ByteData(8)
          ..setInt32(0, (pair[0] * 1000000).round(), Endian.little)
          ..setInt32(4, (pair[1] * 1000000).round(), Endian.little);
        frame.setRange(136, 144, data.buffer.asUint8List());
        final position = MeshCoreCompanionCodec.parseContact(frame).position!;
        expect(position.latitude, closeTo(pair[0], 0.000001));
        expect(position.longitude, closeTo(pair[1], 0.000001));
        expect(position.canProject, isTrue);
        expect(position.toString(), isNot(contains(pair[0].toString())));
      }
      expect(
        MeshCoreCompanionCodec.parseContact(contactFrame()).position,
        isNull,
      );
      final polar = contactFrame();
      final data = ByteData(8)
        ..setInt32(0, 90000000, Endian.little)
        ..setInt32(4, 1000000, Endian.little);
      polar.setRange(136, 144, data.buffer.asUint8List());
      expect(
        MeshCoreCompanionCodec.parseContact(polar).position!.canProject,
        isFalse,
      );
      data.setInt32(0, 91000000, Endian.little);
      polar.setRange(136, 144, data.buffer.asUint8List());
      expect(MeshCoreCompanionCodec.parseContact(polar).position, isNull);
    },
  );

  test(
    'contact parser rejects truncation, invalid identities, bytes and UTF-8',
    () {
      final badKey = contactFrame()..[1] = 0;
      final badName = contactFrame()..[100] = 0xff;
      final badByte = contactFrame()..[147] = 256;
      for (final frame in [
        contactFrame().sublist(0, 147),
        [...contactFrame(), 0],
        contactFrame(code: 0x80),
        badKey,
        badName,
        badByte,
      ]) {
        expect(
          () => MeshCoreCompanionCodec.parseContact(frame),
          throwsFormatException,
        );
      }
    },
  );
}
