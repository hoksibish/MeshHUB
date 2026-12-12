import 'dart:async';

import 'package:meshhub_domain/meshcore_protocol.dart';
import 'package:meshhub_domain/meshcore_repeater.dart';

/// One volatile remote operation at a time. No retries, history or credential store.
class MeshCoreRepeaterSession {
  MeshCoreRepeaterSession({
    required this.send,
    required this.canUse,
    required this.changed,
    required this.clock,
    this.timeout = const Duration(seconds: 45),
  });

  final Future<List<int>> Function(List<int>) send;
  final bool Function(String) canUse;
  final void Function() changed;
  final DateTime Function() clock;
  final Duration timeout;
  String? publicKey;
  bool authenticated = false;
  bool busy = false;
  bool needsReconnect = false;
  String status = 'Log in to manage this repeater over MeshCore.';
  String? response;
  final _readings = <String, ({String value, DateTime receivedAt})>{};
  ({String value, DateTime receivedAt})? readingFor(String command) =>
      _readings[command];
  String? _readingCommand;
  MeshCoreRepeaterStatus? remoteStatus;
  DateTime? remoteStatusAt;
  DateTime? lastReplyAt;
  DateTime? administratorLoginAt;
  bool? sentByFlood;
  int? companionErrorCode;
  bool companionAccepted = false;
  MeshCoreRepeaterTelemetry? telemetry;
  DateTime? telemetryAt;
  int? _requestCode;
  Completer<bool>? _remote;
  bool _login = false;
  String? _tag;
  int _sequence = 0;
  int _generation = 0;

  bool available(String key) =>
      RegExp(r'^[0-9a-f]{64}$').hasMatch(key) &&
      !busy &&
      !needsReconnect &&
      canUse(key);
  bool authorized(String key) =>
      authenticated && publicKey == key && available(key);

  void reset() {
    _generation++;
    if (_remote?.isCompleted == false) _remote!.complete(false);
    _remote = null;
    publicKey = null;
    authenticated = busy = needsReconnect = false;
    response = null;
    _readings.clear();
    remoteStatus = null;
    telemetry = null;
    telemetryAt = null;
    remoteStatusAt = lastReplyAt = administratorLoginAt = null;
    sentByFlood = null;
    companionErrorCode = null;
    companionAccepted = false;
    _tag = null;
    status = 'Log in to manage this repeater over MeshCore.';
  }

  Future<void> login(String key, String password) async {
    if (!available(key)) return;
    final frame = MeshCoreRepeaterCodec.login(key, password);
    if (publicKey != key) {
      _readings.clear();
      remoteStatus = null;
      telemetry = null;
      telemetryAt = null;
      remoteStatusAt = lastReplyAt = null;
    }
    administratorLoginAt = null;
    publicKey = key;
    authenticated = false;
    await _run(frame, login: true);
  }

  Future<void> readStatus(String key) async {
    if (!authorized(key)) return;
    await _run(MeshCoreRepeaterCodec.statusRequest(key), login: false);
  }

  Future<void> readTelemetry(String key) async {
    if (!authorized(key)) return;
    await _run(MeshCoreRepeaterCodec.telemetryRequest(key), login: false);
  }

  Future<void> command(
    String key,
    String command, {
    bool confirmed = false,
  }) async {
    if (!authorized(key)) return;
    // Only these exact queries bypass change confirmation. Never classify by prefix.
    if (!readCommands.contains(command) && !confirmed) {
      throw StateError('Confirm this remote command before sending');
    }
    if (_sequence >= 256) {
      needsReconnect = true;
      status = 'Restart MeshHUB before issuing more repeater commands.';
      changed();
      return;
    }
    final tag = (_sequence++).toRadixString(16).padLeft(2, '0');
    final frame = MeshCoreRepeaterCodec.command(
      key,
      '$tag|$command',
      clock().millisecondsSinceEpoch ~/ 1000,
    );
    _tag = '$tag|';
    _readingCommand = readCommands.contains(command) ? command : null;
    await _run(frame, login: false);
  }

  static const readCommands = [
    'ver',
    'get name',
    'get radio',
    'get tx',
    'get repeat',
    'get advert.interval',
    'get flood.advert.interval',
    'time',
    'neighbors',
    'gps',
    'gps fix_stats',
  ];

  Future<void> _run(List<int> frame, {required bool login}) async {
    final generation = _generation;
    final remote = Completer<bool>();
    _remote = remote;
    _login = login;
    _requestCode = frame.first;
    companionAccepted = false;
    companionErrorCode = null;
    sentByFlood = null;
    busy = true;
    response = null;
    status = login ? 'Sending repeater login…' : 'Sending request to repeater…';
    changed();
    try {
      final ack = await send(frame);
      if (login) frame.fillRange(33, frame.length, 0);
      if (generation != _generation) return;
      if (MeshCoreCompanionCodec.parseSendResponse(ack, channel: false) ==
          MeshCoreLocalSendResult.rejectedByRadio) {
        companionErrorCode = ack[1];
        status = 'Companion rejected the request. Check contact and firmware support.';
        return;
      }
      companionAccepted = true;
      sentByFlood = ack[1] == 1;
      if (!remote.isCompleted) {
        status = 'Accepted by companion · waiting for repeater response';
        changed();
      }
      await remote.future.timeout(timeout);
    } catch (_) {
      if (generation == _generation) {
        needsReconnect = true;
        authenticated = false;
        status = companionAccepted
            ? 'No matching repeater reply before timeout. Reconnect before retrying and verify any changes independently.'
            : 'Could not confirm companion acceptance. Reconnect before retrying and verify any changes independently.';
      }
    } finally {
      // Overwrite our encoded credential buffer after the BLE write completes.
      if (login) frame.fillRange(33, frame.length, 0);
      if (generation == _generation) {
        busy = false;
        _remote = null;
        _tag = null;
        _readingCommand = null;
        changed();
      }
    }
  }

  /// Returns true for administrative frames so they never enter chat/history.
  bool onFrame(List<int> frame) {
    if (frame.isEmpty) return false;
    final loginReply = frame[0] == 0x85 || frame[0] == 0x86;
    final cliReply = frame[0] == 16 && frame.length > 11 && frame[11] == 1;
    final statusReply = frame[0] == 0x87;
    final telemetryReply = frame[0] == 0x8b;
    if (!loginReply && !cliReply && !statusReply && !telemetryReply) {
      return false;
    }
    final remote = _remote;
    final key = publicKey;
    if (remote == null || remote.isCompleted || key == null || !canUse(key)) {
      return true;
    }
    if (frame.any((b) => b < 0 || b > 255)) return true;
    if (loginReply && _login) {
      if ((frame[0] == 0x85 && ![8, 12, 13, 14].contains(frame.length)) ||
          (frame[0] == 0x86 && frame.length != 8) ||
          MeshCoreRepeaterCodec.prefix(frame.sublist(2, 8)) !=
              key.substring(0, 12)) {
        return true;
      }
      authenticated = frame[0] == 0x85 && frame[1] == 1;
      if (frame[0] == 0x85) lastReplyAt = clock();
      if (authenticated) administratorLoginAt = lastReplyAt;
      status = authenticated
          ? 'Repeater confirmed administrator login'
          : frame[0] == 0x85
          ? 'Repeater replied without granting administrator access.'
          : 'Companion reported a failed repeater login.';
      remote.complete(authenticated);
      changed();
    } else if (statusReply && _requestCode == 27) {
      try {
        final reading = MeshCoreRepeaterCodec.statusReply(frame);
        if (reading.senderKeyPrefix != key.substring(0, 12)) return true;
        remoteStatus = reading;
        remoteStatusAt = lastReplyAt = clock();
        status = 'Repeater status received';
        remote.complete(true);
        changed();
      } on FormatException {
        // An unrelated or unsupported status frame does not confirm a reply.
      }
    } else if (telemetryReply && _requestCode == 39) {
      try {
        final reading = MeshCoreRepeaterCodec.telemetryReply(frame);
        if (reading.senderKeyPrefix != key.substring(0, 12)) return true;
        telemetry = reading;
        telemetryAt = lastReplyAt = clock();
        status = 'Repeater telemetry received';
        remote.complete(true);
        changed();
      } on FormatException {
        // An unrelated or malformed telemetry frame does not confirm a reply.
      }
    } else if (cliReply && _requestCode == 2) {
      try {
        final reply = MeshCoreRepeaterCodec.reply(frame);
        if (reply.senderKeyPrefix != key.substring(0, 12) ||
            _tag == null ||
            !reply.text.startsWith(_tag!)) {
          return true;
        }
        response = reply.text.substring(_tag!.length);
        final receivedAt = clock();
        lastReplyAt = receivedAt;
        if (_readingCommand case final command?) {
          _readings[command] = (value: response!, receivedAt: receivedAt);
        }
        status = 'Repeater replied · review its response below';
        remote.complete(true);
        changed();
      } on FormatException {
        // Untrusted malformed traffic cannot complete an administrative request.
      }
    }
    return true;
  }
}
