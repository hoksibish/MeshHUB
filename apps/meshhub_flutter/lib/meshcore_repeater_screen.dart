import 'package:material_ui/material_ui.dart';
import 'package:meshhub_domain/meshcore_protocol.dart';

import 'field_session.dart';
import 'meshcore_repeater_session.dart';
import 'modern_shell.dart';

class MeshCoreRepeaterScreen extends StatefulWidget {
  const MeshCoreRepeaterScreen({
    super.key,
    required this.session,
    required this.node,
  });
  final MeshCoreFieldSession session;
  final MeshCoreContact node;

  @override
  State<MeshCoreRepeaterScreen> createState() => _MeshCoreRepeaterScreenState();
}

class _MeshCoreRepeaterScreenState extends State<MeshCoreRepeaterScreen> {
  final password = TextEditingController();
  final command = TextEditingController();
  String? error;
  bool _showPassword = false;
  bool _hideCommand = false;

  @override
  void initState() {
    super.initState();
    widget.session.addListener(_changed);
  }

  void _changed() {
    if (!widget.session.connected) {
      password.clear();
      command.clear();
      _showPassword = false;
    }
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    widget.session.removeListener(_changed);
    password.dispose();
    command.dispose();
    super.dispose();
  }

  Future<void> login() async {
    final secret = password.text;
    password.clear();
    _showPassword = false;
    try {
      setState(() => error = null);
      final manager = widget.session.repeater;
      final key = widget.node.publicKey;
      await manager.login(key, secret);
      if (mounted && manager.authorized(key)) {
        await manager.readStatus(key);
      }
    } on ArgumentError {
      if (mounted) {
        setState(() => error = 'Password must fit 15 UTF-8 bytes without NUL.');
      }
    }
  }

  Future<void> send(String text) async {
    final key = widget.node.publicKey;
    final manager = widget.session.repeater;
    final changes = !MeshCoreRepeaterSession.readCommands.contains(text);
    if (changes) {
      final accepted = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Send remote command?'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Repeater: ${widget.node.name}\nMeshCore key: $key'),
                const SizedBox(height: 12),
                Text(text),
                const SizedBox(height: 12),
                const Text(
                  'This can change settings, credentials, routing or restart the repeater. Record current settings first. Radio or password changes may require physical access or the official client to recover. A timeout does not mean the change failed.',
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Send to repeater'),
            ),
          ],
        ),
      );
      if (!mounted || accepted != true || !manager.authorized(key)) return;
    }
    try {
      setState(() => error = null);
      await manager.command(key, text, confirmed: changes);
    } on ArgumentError {
      if (mounted) {
        setState(
          () => error = 'Use one command, at most 130 UTF-8 bytes, without control characters.',
        );
      }
    }
  }

  Future<void> _editSetting(String name, String field, String hint) async {
    var value = '';
    final input = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Edit $name'),
        content: TextField(
          autofocus: true,
          onChanged: (text) => value = text,
          decoration: InputDecoration(labelText: name, helperText: hint),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, value.trim()),
            child: const Text('Review change'),
          ),
        ],
      ),
    );
    if (!mounted || input == null || input.isEmpty) return;
    await send('set $field $input');
  }

  String _time(DateTime time) =>
      MaterialLocalizations.of(context)
          .formatTimeOfDay(TimeOfDay.fromDateTime(time.toLocal()));

  Widget _connectionCard(MeshCoreRepeaterSession manager, bool selected) {
    final companionConnected = widget.session.connected;
    final admin = selected && manager.authenticated;
    final lastReply = selected ? manager.lastReplyAt : null;
    final loginAt = selected ? manager.administratorLoginAt : null;
    final route = selected ? manager.sentByFlood : null;
    final code = selected ? manager.companionErrorCode : null;
    final status = selected
        ? manager.status
        : 'Send a login request to this repeater.';
    final name = widget.node.name;
    return _surface(
      featured: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _iconBadge(Icons.cell_tower),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name.isEmpty ? 'Unnamed repeater' : name,
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    const Text('MeshCore repeater'),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              Chip(
                avatar: Icon(companionConnected ? Icons.link : Icons.link_off),
                label: Text(
                  companionConnected
                      ? 'Companion connected'
                      : 'Companion disconnected',
                ),
              ),
              Chip(
                avatar: Icon(admin ? Icons.verified_user : Icons.lock_outline),
                label: Text(admin ? 'Admin verified' : 'Admin unverified'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(status),
          if (loginAt != null)
            Text('Administrator login verified at ${_time(loginAt)}'),
          if (lastReply != null)
            Text('Last repeater reply at ${_time(lastReply)}')
          else
            const Text('Waiting for the first verified repeater reply.'),
          if (route != null)
            Text(
              'Last request accepted by companion · ${route ? 'Flood' : 'Direct'}',
            ),
          if (code != null) Text('Companion error code $code'),
          if (selected && manager.busy) ...[
            const SizedBox(height: 8),
            const LinearProgressIndicator(),
          ],
          const SizedBox(height: 10),
          SelectableText(
            widget.node.publicKey,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }

  Widget _statusCard(
    MeshCoreRepeaterSession manager,
    bool selected,
    bool authorized,
  ) {
    final reading = selected ? manager.remoteStatus : null;
    final metrics = [
      (
        Icons.battery_std,
        'Battery',
        reading == null
            ? null
            : '${(reading.batteryMillivolts / 1000).toStringAsFixed(2)} V',
      ),
      (
        Icons.schedule,
        'Uptime',
        reading == null
            ? null
            : '${reading.uptimeSeconds ~/ 3600} h ${reading.uptimeSeconds ~/ 60 % 60} min',
      ),
      (
        Icons.signal_cellular_alt,
        'Last RSSI',
        reading == null ? null : '${reading.lastRssi} dBm',
      ),
      (
        Icons.graphic_eq,
        'Last SNR',
        reading == null ? null : '${reading.lastSnr} dB',
      ),
      (
        Icons.multiline_chart,
        'Noise floor',
        reading == null ? null : '${reading.noiseFloor} dBm',
      ),
      (
        Icons.arrow_downward,
        'Packets received',
        reading?.receivedPackets.toString(),
      ),
      (Icons.arrow_upward, 'Packets sent', reading?.sentPackets.toString()),
      (Icons.queue, 'Transmit queue', reading?.txQueueLength.toString()),
      (
        Icons.timer_outlined,
        'TX / RX airtime',
        reading == null
            ? null
            : '${reading.txAirtimeSeconds} / ${reading.rxAirtimeSeconds} s',
      ),
      (
        Icons.error_outline,
        'Receive errors',
        reading?.receiveErrors.toString(),
      ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _surface(
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 16,
            runSpacing: 8,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Repeater status',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  Text(
                    reading == null
                        ? 'No status reply yet'
                        : 'Last status reply at ${_time(manager.remoteStatusAt!)}',
                  ),
                ],
              ),
              FilledButton.icon(
                onPressed: authorized
                    ? () => manager.readStatus(widget.node.publicKey)
                    : null,
                icon: const Icon(Icons.network_check),
                label: const Text('Check link / refresh status'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        LayoutBuilder(
          builder: (context, constraints) {
            final count = constraints.maxWidth >= 850
                ? 5
                : constraints.maxWidth >= 470
                ? 3
                : constraints.maxWidth >= 240
                ? 2
                : 1;
            final tileWidth = (constraints.maxWidth - (count - 1) * 8) / count;
            return Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final (icon, label, value) in metrics)
                  SizedBox(
                    width: tileWidth,
                    child: _surface(
                      padding: 12,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _iconBadge(icon, compact: true),
                          const SizedBox(height: 8),
                          Text(
                            label,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                          Text(
                            value ?? '—',
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }

  static const _queries = {
    'Settings': [
      ('ver', 'Firmware version', null, null),
      ('get name', 'Name', 'name', 'Repeater name'),
      ('get radio', 'Radio parameters', null, null),
      ('get tx', 'Transmit power', 'tx', 'dBm'),
      ('get repeat', 'Repeating', 'repeat', 'on or off'),
      (
        'get advert.interval',
        'Local advert interval',
        'advert.interval',
        'Minutes',
      ),
      (
        'get flood.advert.interval',
        'Flood advert interval',
        'flood.advert.interval',
        'Hours',
      ),
      ('time', 'Repeater clock', null, null),
    ],
    'Neighbors': [('neighbors', 'Heard neighbors', null, null)],
    'GPS': [
      ('gps', 'GPS status', null, null),
      ('gps fix_stats', 'GPS fix statistics', null, null),
    ],
  };

  Widget _iconBadge(IconData icon, {bool compact = false}) {
    final colors = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.primary.withValues(alpha: .12),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Padding(
        padding: EdgeInsets.all(compact ? 6 : 10),
        child: Icon(icon, size: compact ? 17 : 26, color: colors.primary),
      ),
    );
  }

  Widget _surface({
    required Widget child,
    bool featured = false,
    double padding = 16,
  }) {
    final colors = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: meshPanelDecoration(colors, featured: featured),
      child: Padding(padding: EdgeInsets.all(padding), child: child),
    );
  }

  Widget _panel(String title, List<Widget> children) => _surface(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(title, style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        ...children,
      ],
    ),
  );

  Widget _telemetryPanel(
    MeshCoreRepeaterSession manager,
    bool selected,
    bool authorized,
  ) {
    final telemetry = selected ? manager.telemetry : null;
    return _panel('Telemetry', [
      if (telemetry == null)
        const Text('No sensor readings yet.')
      else ...[
        Text('Last telemetry reply at ${_time(manager.telemetryAt!)}'),
        for (final reading in telemetry.readings.entries)
          ListTile(title: Text(reading.key), trailing: Text(reading.value)),
        if (telemetry.unsupportedType case final type?)
          Text('Additional sensor type $type requires decoder support.'),
        if (telemetry.readings.isEmpty && telemetry.unsupportedType == null)
          const Text('The repeater returned an empty sensor report.'),
      ],
      Align(
        alignment: Alignment.centerLeft,
        child: OutlinedButton.icon(
          onPressed: authorized
              ? () => manager.readTelemetry(widget.node.publicKey)
              : null,
          icon: const Icon(Icons.sensors),
          label: const Text('Read telemetry'),
        ),
      ),
    ]);
  }

  Widget _readout(
    MeshCoreRepeaterSession manager,
    bool selected,
    bool authorized,
    String query,
    String label,
    String? field,
    String? hint,
  ) {
    final reading = selected ? manager.readingFor(query) : null;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: Theme.of(context).textTheme.labelLarge),
                if (reading == null)
                  const Text('No reading yet')
                else ...[
                  SelectableText(
                    reading.value.isEmpty ? 'Empty reply' : reading.value,
                  ),
                  Text(
                    'Read at ${_time(reading.receivedAt)}',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ],
            ),
          ),
          IconButton(
            tooltip: 'Read ${label.toLowerCase()}',
            onPressed: authorized ? () => send(query) : null,
            icon: const Icon(Icons.refresh),
          ),
          if (field != null)
            IconButton(
              tooltip: 'Edit ${label.toLowerCase()}',
              onPressed: authorized
                  ? () => _editSetting(label, field, hint!)
                  : null,
              icon: const Icon(Icons.edit_outlined),
            ),
        ],
      ),
    );
  }

  Widget _dashboard(
    MeshCoreRepeaterSession manager,
    bool selected,
    bool authorized,
  ) {
    Widget readouts(String title) => _panel(title, [
      for (final (query, label, field, hint) in _queries[title]!)
        _readout(manager, selected, authorized, query, label, field, hint),
    ]);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _statusCard(manager, selected, authorized),
        const SizedBox(height: 16),
        LayoutBuilder(
          builder: (context, constraints) {
            final telemetry = _telemetryPanel(manager, selected, authorized);
            final neighbors = readouts('Neighbors');
            final gps = readouts('GPS');
            final settings = readouts('Settings');
            if (constraints.maxWidth < 760) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  telemetry,
                  const SizedBox(height: 12),
                  neighbors,
                  const SizedBox(height: 12),
                  gps,
                  const SizedBox(height: 12),
                  settings,
                ],
              );
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      telemetry,
                      const SizedBox(height: 12),
                      neighbors,
                      const SizedBox(height: 12),
                      gps,
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(child: settings),
              ],
            );
          },
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final manager = widget.session.repeater;
    final key = widget.node.publicKey;
    final authorized = manager.authorized(key);
    final selected = manager.publicKey == key;
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Manage repeater')),
      body: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color.alphaBlend(
                colors.primary.withValues(alpha: .10),
                colors.surface,
              ),
              colors.surface,
              Color.alphaBlend(
                colors.tertiary.withValues(alpha: .07),
                colors.surface,
              ),
            ],
          ),
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1120),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _connectionCard(manager, selected),
                  const SizedBox(height: 12),
                  if (!widget.session.contactIsStored(key))
                    const Text(
                      'This repeater is advertisement-only. Add it to the companion contact list with the official client, then refresh nodes.',
                    ),
                  if (!widget.session.connected)
                    const Text('Reconnect your MeshCore companion in Radios.'),
                  if (!widget.session.receiveMessages)
                    const Text('Receiving must be enabled for remote replies.'),
                  TextField(
                    controller: password,
                    obscureText: !_showPassword,
                    enableSuggestions: false,
                    autocorrect: false,
                    decoration: InputDecoration(
                      labelText: 'Repeater administrator password',
                      suffixIcon: IconButton(
                        tooltip: _showPassword
                            ? 'Hide password'
                            : 'Show password',
                        onPressed: () =>
                            setState(() => _showPassword = !_showPassword),
                        icon: Icon(
                          _showPassword
                              ? Icons.visibility_off
                              : Icons.visibility,
                        ),
                      ),
                      helperText: 'Blank uses existing ACL access. Login also requests status.',
                    ),
                    enabled: manager.available(key),
                  ),
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: FilledButton.icon(
                      onPressed: manager.available(key) ? login : null,
                      icon: const Icon(Icons.lock_open),
                      label: const Text('Log in over mesh'),
                    ),
                  ),
                  const SizedBox(height: 16),
                  _dashboard(manager, selected, authorized),
                  const SizedBox(height: 16),
                  Text(
                    'Remote CLI',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  TextField(
                    controller: command,
                    enabled: authorized,
                    obscureText: _hideCommand,
                    enableSuggestions: false,
                    autocorrect: false,
                    decoration: InputDecoration(
                      labelText: 'Advanced repeater command',
                      suffixIcon: IconButton(
                        tooltip: _hideCommand ? 'Show command' : 'Hide command',
                        onPressed: () =>
                            setState(() => _hideCommand = !_hideCommand),
                        icon: Icon(
                          _hideCommand
                              ? Icons.visibility
                              : Icons.visibility_off,
                        ),
                      ),
                      helperText:
                          'Reviewed before sending. Up to 130 UTF-8 bytes.',
                    ),
                  ),
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: OutlinedButton(
                      onPressed: authorized ? () => send(command.text) : null,
                      child: const Text('Review command'),
                    ),
                  ),
                  if (error != null)
                    Text(
                      error!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  if ((selected ? manager.response : null) case final response?)
                    _panel('Latest command response', [
                      SelectableText(response),
                    ]),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
