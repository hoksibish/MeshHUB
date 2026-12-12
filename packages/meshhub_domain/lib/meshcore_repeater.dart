import 'dart:convert';
import 'dart:typed_data';

import 'meshcore_protocol.dart';
import 'meshhub_domain.dart';

/// Remote MeshCore administration, never commands for the local companion.
abstract final class MeshCoreRepeaterCodec {
  static List<int> login(String publicKey, String password) {
    final bytes = utf8.encode(password);
    if (bytes.length > 15 || bytes.contains(0)) {
      throw ArgumentError('Password must fit 15 UTF-8 bytes without NUL');
    }
    return [26, ...keyBytes(publicKey), ...bytes];
  }

  static List<int> statusRequest(String publicKey) => [
    27,
    ...keyBytes(publicKey),
  ];

  static MeshCoreRepeaterStatus statusReply(List<int> frame) {
    // The companion can forward four RF padding bytes after RepeaterStats.
    final validLength =
        frame.length == 64 ||
        (frame.length == 68 && frame.skip(64).every((byte) => byte == 0));
    if (!validLength ||
        frame[0] != 0x87 ||
        frame[1] != 0 ||
        frame.any((byte) => byte < 0 || byte > 255)) {
      throw const FormatException('Unsupported repeater status frame');
    }
    final data = ByteData.sublistView(Uint8List.fromList(frame), 8);
    return MeshCoreRepeaterStatus(
      senderKeyPrefix: prefix(frame.sublist(2, 8)),
      batteryMillivolts: data.getUint16(0, Endian.little),
      txQueueLength: data.getUint16(2, Endian.little),
      noiseFloor: data.getInt16(4, Endian.little),
      lastRssi: data.getInt16(6, Endian.little),
      receivedPackets: data.getUint32(8, Endian.little),
      sentPackets: data.getUint32(12, Endian.little),
      txAirtimeSeconds: data.getUint32(16, Endian.little),
      uptimeSeconds: data.getUint32(20, Endian.little),
      lastSnr: data.getInt16(42, Endian.little) / 4,
      rxAirtimeSeconds: data.getUint32(48, Endian.little),
      receiveErrors: data.getUint32(52, Endian.little),
    );
  }

  static List<int> telemetryRequest(String publicKey) => [
    39,
    0,
    0,
    0,
    ...keyBytes(publicKey),
  ];

  static MeshCoreRepeaterTelemetry telemetryReply(List<int> frame) {
    if (frame.length < 8 ||
        frame.length > 176 ||
        frame[0] != 0x8b ||
        frame[1] != 0 ||
        frame.any((byte) => byte < 0 || byte > 255)) {
      throw const FormatException('Invalid repeater telemetry frame');
    }
    final data = ByteData.sublistView(Uint8List.fromList(frame), 8);
    final readings = <String, String>{};
    var offset = 0;
    while (offset < data.lengthInBytes) {
      // Over-the-air responses may retain AES zero padding after the last value.
      if (frame.length % 16 == 4 &&
          data.lengthInBytes - offset <= 15 &&
          frame.skip(8 + offset).every((byte) => byte == 0)) {
        break;
      }
      if (offset + 2 > data.lengthInBytes) {
        throw const FormatException('Truncated repeater telemetry header');
      }
      final channel = data.getUint8(offset++);
      final type = data.getUint8(offset++);
      final (label, size, scale, unit, signed) = switch (type) {
        0x67 => ('Temperature', 2, 0.1, '°C', true),
        0x68 => ('Humidity', 1, 0.5, '%', false),
        0x73 => ('Pressure', 2, 0.1, 'hPa', false),
        0x74 => ('Voltage', 2, 0.01, 'V', false),
        _ => ('', 0, 0.0, '', false),
      };
      if (size == 0) {
        return MeshCoreRepeaterTelemetry(
          prefix(frame.sublist(2, 8)),
          Map.unmodifiable(readings),
          type,
        );
      }
      if (offset + size > data.lengthInBytes) {
        throw const FormatException('Truncated repeater telemetry value');
      }
      final value = size == 1
          ? data.getUint8(offset)
          : signed
          ? data.getInt16(offset)
          : data.getUint16(offset);
      readings['$label · channel $channel'] =
          '${(value * scale).toStringAsFixed(scale == 0.01 ? 2 : 1)} $unit';
      offset += size;
    }
    return MeshCoreRepeaterTelemetry(
      prefix(frame.sublist(2, 8)),
      Map.unmodifiable(readings),
      null,
    );
  }

  static List<int> keyBytes(String key) {
    if (!RegExp(r'^[0-9a-f]{64}$').hasMatch(key) || key == '0' * 64) {
      throw ArgumentError('Expected a full MeshCore public key');
    }
    return [
      for (var i = 0; i < 64; i += 2)
        int.parse(key.substring(i, i + 2), radix: 16),
    ];
  }

  static List<int> command(String publicKey, String text, int timestamp) {
    keyBytes(publicKey);
    if (text.trim().isEmpty || text.contains(RegExp(r'[\x00-\x1f\x7f]'))) {
      throw ArgumentError('Enter one command without control characters');
    }
    final frame = MeshCoreCompanionCodec.encodeDirectText(
      target: ConversationTarget(
        protocol: MeshProtocol.meshCore,
        id: publicKey.substring(0, 12),
      ),
      timestampSeconds: timestamp,
      text: text,
    );
    frame[1] = 1; // TXT_TYPE_CLI_DATA; isolated from ordinary chat.
    return frame;
  }

  static String prefix(List<int> bytes) =>
      bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();

  /// CLI v3 replies have the same layout as direct text, with type 1.
  static MeshCoreIncomingText reply(List<int> frame) {
    if (frame.length < 17 || frame[0] != 16 || frame[11] != 1) {
      throw const FormatException('Not a repeater CLI reply');
    }
    final plain = List<int>.of(frame)..[11] = 0;
    return MeshCoreCompanionCodec.parseIncomingText(plain, maxChannels: 1);
  }
}

final class MeshCoreRepeaterStatus {
  const MeshCoreRepeaterStatus({
    required this.senderKeyPrefix,
    required this.batteryMillivolts,
    required this.txQueueLength,
    required this.noiseFloor,
    required this.lastRssi,
    required this.receivedPackets,
    required this.sentPackets,
    required this.txAirtimeSeconds,
    required this.uptimeSeconds,
    required this.lastSnr,
    required this.rxAirtimeSeconds,
    required this.receiveErrors,
  });

  final String senderKeyPrefix;
  final int batteryMillivolts;
  final int txQueueLength;
  final int noiseFloor;
  final int lastRssi;
  final int receivedPackets;
  final int sentPackets;
  final int txAirtimeSeconds;
  final int uptimeSeconds;
  final double lastSnr;
  final int rxAirtimeSeconds;
  final int receiveErrors;
}

final class MeshCoreRepeaterTelemetry {
  const MeshCoreRepeaterTelemetry(
    this.senderKeyPrefix,
    this.readings,
    this.unsupportedType,
  );

  final String senderKeyPrefix;
  final Map<String, String> readings;
  final int? unsupportedType;
}
