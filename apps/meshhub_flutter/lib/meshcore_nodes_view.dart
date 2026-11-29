import 'package:material_ui/material_ui.dart';
import 'package:meshhub_domain/meshcore_protocol.dart';

import 'field_session.dart';

/// Public, session-only node metadata supplied by the selected MeshCore radio.
class MeshCoreNodesView extends StatefulWidget {
  const MeshCoreNodesView({
    super.key,
    required this.session,
    required this.onRadioDetails,
    this.onShowMap,
  });

  final MeshCoreFieldSession session;
  final VoidCallback onRadioDetails;
  final ValueChanged<MeshCoreContact>? onShowMap;

  @override
  State<MeshCoreNodesView> createState() => _MeshCoreNodesViewState();
}

class _MeshCoreNodesViewState extends State<MeshCoreNodesView> {
  bool repeatersOnly = false;
  String query = '';

  @override
  void initState() {
    super.initState();
    widget.session.addListener(_changed);
  }

  @override
  void didUpdateWidget(MeshCoreNodesView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.session != widget.session) {
      oldWidget.session.removeListener(_changed);
      widget.session.addListener(_changed);
    }
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    widget.session.removeListener(_changed);
    super.dispose();
  }

  String timestamp(int seconds) => seconds == 0
      ? 'Unknown'
      : DateTime.fromMillisecondsSinceEpoch(
          seconds * 1000,
          isUtc: true,
        ).toIso8601String();

  Widget nodeCard(MeshCoreContact node) {
    final session = widget.session;
    final heard = session.contactHeardAt(node.publicKey);
    return Card(
      key: ValueKey('meshcore-node-${node.publicKey}'),
      child: ExpansionTile(
        leading: Icon(node.isRepeater ? Icons.cell_tower : Icons.hub_outlined),
        title: Text(node.name.isEmpty ? 'Unnamed node' : node.name),
        subtitle: Text(
          'MeshCore · ${node.role}\n'
          '${heard == null ? 'Stored contact · reachability unknown' : 'Advertisement observed this session · reachability unknown'}',
        ),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        expandedCrossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SelectableText('Public key: ${node.publicKey}'),
          const SizedBox(height: 8),
          Text(
            'Advertised time (node clock, UTC): ${timestamp(node.advertisedAtSeconds)}',
          ),
          Text(
            'Last heard by this app: ${heard?.toLocal().toString() ?? 'Not observed this session'}',
          ),
          Text(
            session.contactIsStored(node.publicKey)
                ? 'Source: connected radio contact list'
                : 'Source: live advertisement; not confirmed in radio contact list',
          ),
          const SizedBox(height: 8),
          Text(
            node.position == null
                ? 'Position not reported'
                : 'Reported position: ${node.position!.latitude.toStringAsFixed(6)}, ${node.position!.longitude.toStringAsFixed(6)}',
          ),
          if (node.position?.canProject == true && widget.onShowMap != null)
            TextButton.icon(
              onPressed: () => widget.onShowMap!(node),
              icon: const Icon(Icons.map_outlined),
              label: const Text('View on map'),
            ),
          const SizedBox(height: 8),
          const Text(
            'An advertisement may have been relayed. It does not confirm a direct link, distance, or current delivery. Signal and battery are unavailable.',
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final session = widget.session;
    final all = session.contacts;
    final nodes =
        all
            .where(
              (node) =>
                  (!repeatersOnly || node.isRepeater) &&
                  ('${node.name} ${node.publicKey} ${node.role}'
                      .toLowerCase()
                      .contains(query.toLowerCase())),
            )
            .toList()
          ..sort((a, b) {
            if (a.isRepeater != b.isRepeater) return a.isRepeater ? -1 : 1;
            final byName = a.name.toLowerCase().compareTo(b.name.toLowerCase());
            return byName == 0 ? a.publicKey.compareTo(b.publicKey) : byName;
          });
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text(
          'Node inventory',
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const SizedBox(height: 8),
        const Text(
          'MeshCore contacts and advertisements from your connected radio. Stored entries can be old; nearby nodes appear only when the radio reports them.',
        ),
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${all.length} nodes · ${all.where((n) => n.isRepeater).length} repeaters',
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    FilledButton.icon(
                      onPressed: session.canRefreshContacts
                          ? session.refreshContacts
                          : null,
                      icon: const Icon(Icons.refresh),
                      label: const Text('Refresh nodes'),
                    ),
                    OutlinedButton.icon(
                      onPressed: widget.onRadioDetails,
                      icon: const Icon(Icons.router_outlined),
                      label: const Text('Radio details'),
                    ),
                    FilterChip(
                      label: const Text('Repeaters only'),
                      selected: repeatersOnly,
                      onSelected: (value) =>
                          setState(() => repeatersOnly = value),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  decoration: const InputDecoration(
                    labelText: 'Search nodes',
                    prefixIcon: Icon(Icons.search),
                  ),
                  onChanged: (value) => setState(() => query = value),
                ),
              ],
            ),
          ),
        ),
        if (session.contactsLoading) ...[
          const LinearProgressIndicator(),
          const Text('Reading the radio contact list…'),
        ],
        if (session.contactsError != null)
          Text(
            session.contactsError!,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        if (session.contactsNotice != null) Text(session.contactsNotice!),
        if (!session.connected)
          const Text(
            'Connect a MeshCore companion in Radios to load nodes. Meshtastic node inventory is not supported yet.',
          )
        else if (all.isEmpty &&
            !session.contactsLoading &&
            session.contactsError == null)
          Text(
            session.contactsLoaded
                ? 'No nodes reported yet. Leave the radio connected to receive advertisements. Check the repeater is MeshCore and uses compatible radio settings; this list does not measure coverage.'
                : 'Select Refresh nodes to read the radio contact list.',
          ),
        if (all.isNotEmpty && nodes.isEmpty)
          const Text('No nodes match your search or filter.'),
        for (final node in nodes) nodeCard(node),
        const SizedBox(height: 12),
        const Text(
          'Node details stay in memory for this connection. Refresh reads local radio data without sending an RF probe or changing its contact settings.',
        ),
      ],
    );
  }
}
