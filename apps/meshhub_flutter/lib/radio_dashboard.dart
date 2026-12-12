import 'package:material_ui/material_ui.dart';

import 'field_session.dart';
import 'meshtastic_session.dart';
import 'modern_shell.dart';

/// Presentation of existing session evidence. Opening this page issues no commands.
class RadioDashboard extends StatelessWidget {
  const RadioDashboard({
    super.key,
    required this.session,
    required this.meshtastic,
    required this.onRadios,
    required this.onNodes,
    required this.onMap,
    required this.onChannels,
  });
  final MeshCoreFieldSession session;
  final MeshtasticSession meshtastic;
  final VoidCallback onRadios, onNodes, onMap, onChannels;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final rf = session.connected ? session.identity?.radioPreset : null;
    final contacts = session.contacts;
    final observations =
        contacts
            .map((n) => session.contactHeardAt(n.publicKey))
            .whereType<DateTime>()
            .toList()
          ..sort();
    final cards = <Widget>[
      DashboardReading(
        icon: session.selected?.endpoint != null
            ? Icons.wifi
            : Icons.bluetooth_connected,
        label: 'MeshCore connection',
        value: session.connected
            ? 'Connected'
            : session.connecting
            ? 'Connecting'
            : 'Offline',
        detail: session.connected
            ? '${session.selected?.name ?? 'Selected radio'} · ${session.transportLabel}'
            : session.status,
        onTap: onRadios,
      ),
      DashboardReading(
        icon: Icons.tune,
        label: 'Radio settings',
        value: rf == null
            ? 'Unavailable'
            : '${(rf.frequencyKHz / 1000).toStringAsFixed(3)} MHz',
        detail: rf == null
            ? 'Connect to read the MeshCore radio'
            : 'SF ${rf.spreadingFactor} · ${(rf.bandwidthHz / 1000).toStringAsFixed(1)} kHz · CR ${rf.codingRate}',
        onTap: onRadios,
      ),
      DashboardReading(
        icon: Icons.hub_outlined,
        label: 'Node inventory',
        value: '${contacts.length} nodes',
        detail:
            '${contacts.where((n) => n.isRepeater).length} repeaters · reachability unknown',
        onTap: onNodes,
      ),
      DashboardReading(
        icon: Icons.forum_outlined,
        label: 'MeshCore messages',
        value: '${session.receiveCount} received',
        detail:
            '${session.sendCount} accepted locally · peer delivery unverified',
        onTap: onChannels,
      ),
      const DashboardReading(
        icon: Icons.battery_unknown,
        label: 'Radio battery',
        value: 'Unavailable',
        detail: 'Battery telemetry is not exposed by this integration',
      ),
      DashboardReading(
        icon: Icons.location_on_outlined,
        label: 'Reported node positions',
        value: '${contacts.where((n) => n.position != null).length} reported',
        detail: 'Contact reports · accuracy and current GPS fix unknown',
        onTap: onMap,
      ),
    ];
    final readings = LayoutBuilder(
      builder: (context, bounds) {
        final columns = bounds.maxWidth >= 580
            ? 3
            : bounds.maxWidth >= 320
            ? 2
            : 1;
        final width = (bounds.maxWidth - (columns - 1) * 12) / columns;
        return Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            for (final card in cards) SizedBox(width: width, child: card),
          ],
        );
      },
    );
    final evidence = DecoratedBox(
      decoration: meshPanelDecoration(colors),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Session evidence',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 12),
            Text(
              'Last advertisement observed locally',
              style: TextStyle(color: colors.primary),
            ),
            const SizedBox(height: 6),
            Text(
              observations.isEmpty
                  ? 'Not observed this connection'
                  : observations.last.toLocal().toString(),
            ),
            const SizedBox(height: 12),
            Text(
              '${session.reconnectAttempts} reconnect attempts · ${session.uncertainSendCount} uncertain sends',
            ),
            const SizedBox(height: 12),
            Text(
              session.historyError ??
                  (session.messageHistory == null
                      ? 'History is not enabled in this session.'
                      : '${session.historyPending} history writes pending · ${session.unsavedHistoryCount} unsaved messages'),
            ),
            const Divider(height: 24),
            Text('Meshtastic', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 6),
            Text(
              meshtastic.connected
                  ? 'Connected · ${meshtastic.firmwareVersion ?? 'Firmware unknown'}'
                  : meshtastic.connecting
                  ? 'Connecting'
                  : 'Offline',
            ),
            const Text(
              'Connection and device readback only; live messaging is not implemented.',
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: onRadios,
              icon: const Icon(Icons.router_outlined),
              label: const Text('Manage radios'),
            ),
          ],
        ),
      ),
    );
    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 18),
      children: [
        DecoratedBox(
          decoration: meshPanelDecoration(colors, featured: true),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                MeshIconBadge(
                  icon: Icons.dashboard_outlined,
                  accent: colors.primary,
                  size: 24,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Radio dashboard',
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (context, bounds) => bounds.maxWidth >= 840
              ? Row(
                  key: const ValueKey('dashboard-desktop'),
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 2, child: readings),
                    const SizedBox(width: 16),
                    Expanded(child: evidence),
                  ],
                )
              : Column(
                  children: [readings, const SizedBox(height: 12), evidence],
                ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            FilledButton.icon(
              onPressed: onChannels,
              icon: const Icon(Icons.tag),
              label: const Text('Open channels'),
            ),
            OutlinedButton.icon(
              onPressed: onNodes,
              icon: const Icon(Icons.hub_outlined),
              label: const Text('Browse nodes'),
            ),
            OutlinedButton.icon(
              onPressed: onMap,
              icon: const Icon(Icons.map_outlined),
              label: const Text('Open map'),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Text(
          'Counts cover this app run. Node inventory and advertisement observations clear on disconnect. A laptop connection or saved contact does not prove RF coverage.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    );
  }
}

class DashboardReading extends StatelessWidget {
  const DashboardReading({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
    required this.detail,
    this.onTap,
  });
  final IconData icon;
  final String label, value, detail;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final decoration = meshPanelDecoration(colors);
    return Material(
      color: Colors.transparent,
      borderRadius: decoration.borderRadius,
      clipBehavior: Clip.antiAlias,
      child: Ink(
        decoration: decoration,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: EdgeInsets.all(
              MediaQuery.sizeOf(context).width < 600 ? 12 : 14,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    MeshIconBadge(icon: icon, accent: colors.primary, size: 17),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        label,
                        style: Theme.of(context).textTheme.labelLarge,
                      ),
                    ),
                    if (onTap != null)
                      const Icon(Icons.chevron_right, size: 16),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  value,
                  style: Theme.of(context).textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                Text(
                  detail,
                  style: Theme.of(context).textTheme.bodySmall
                      ?.copyWith(color: colors.onSurfaceVariant),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
