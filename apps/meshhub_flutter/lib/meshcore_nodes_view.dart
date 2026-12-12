import 'package:material_ui/material_ui.dart';
import 'package:meshhub_domain/meshcore_protocol.dart';

import 'field_session.dart';
import 'meshcore_repeater_screen.dart';
import 'node_favorites.dart';

/// Public, session-only node metadata supplied by the selected MeshCore radio.
class MeshCoreNodesView extends StatefulWidget {
  const MeshCoreNodesView({
    super.key,
    required this.session,
    required this.onRadioDetails,
    this.onShowMap,
    this.favorites,
  });

  final MeshCoreFieldSession session;
  final NodeFavorites? favorites;
  final VoidCallback onRadioDetails;
  final ValueChanged<MeshCoreContact>? onShowMap;

  @override
  State<MeshCoreNodesView> createState() => _MeshCoreNodesViewState();
}

class _MeshCoreNodesViewState extends State<MeshCoreNodesView> {
  bool repeatersOnly = false;
  bool favoritesOnly = false;
  final _localFavorites = NodeFavorites();
  NodeFavorites get _store => widget.favorites ?? _localFavorites;
  Set<String> _favorites = {};
  String? _favoritesError;
  String query = '';
  String? selectedKey;

  @override
  void initState() {
    super.initState();
    widget.session.addListener(_changed);
    _loadFavorites();
  }

  @override
  void didUpdateWidget(MeshCoreNodesView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.favorites != widget.favorites) _loadFavorites();
    if (oldWidget.session != widget.session) {
      oldWidget.session.removeListener(_changed);
      widget.session.addListener(_changed);
      selectedKey = null;
    }
  }

  void _loadFavorites() {
    try {
      _favorites = _store.read();
      _favoritesError = null;
    } catch (_) {
      _favorites = {};
      _favoritesError = 'Could not load node favorites.';
    }
  }

  void _toggleFavorite(String key) {
    try {
      final updated = _store.setFavorite(key, !_favorites.contains(key));
      setState(() {
        _favorites = updated;
        _favoritesError = null;
      });
    } catch (_) {
      setState(() => _favoritesError = 'Could not save node favorites.');
    }
  }

  void _changed() {
    if (mounted) {
      setState(() {
        if (!widget.session.contacts.any((n) => n.publicKey == selectedKey)) {
          selectedKey = null;
        }
      });
    }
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

  Widget nodeDetails(MeshCoreContact node) {
    final session = widget.session;
    final heard = session.contactHeardAt(node.publicKey);
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            node.isRepeater ? Icons.cell_tower : Icons.hub_outlined,
            size: 36,
            color: colors.primary,
          ),
          const SizedBox(height: 12),
          Text(
            node.name.isEmpty ? 'Unnamed node' : node.name,
            style: Theme.of(context).textTheme.titleLarge,
          ),
          Text('MeshCore · ${node.role}'),
          const SizedBox(height: 12),
          if (node.isRepeater) ...[
            OutlinedButton.icon(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) =>
                      MeshCoreRepeaterScreen(session: session, node: node),
                ),
              ),
              icon: const Icon(Icons.settings_remote),
              label: const Text('Manage repeater'),
            ),
            const SizedBox(height: 12),
          ],
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              Chip(
                label: Text(
                  session.contactIsStored(node.publicKey)
                      ? 'Stored contact'
                      : 'Advertisement only',
                ),
              ),
              const Chip(label: Text('Reachability unknown')),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: colors.primary.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.location_on_outlined),
                const SizedBox(height: 8),
                Text(
                  node.position == null
                      ? 'Position not reported'
                      : 'Reported position: ${node.position!.latitude.toStringAsFixed(6)}, ${node.position!.longitude.toStringAsFixed(6)}',
                ),
                if (node.position != null) ...[
                  const SizedBox(height: 6),
                  const Text(
                    'Radio contact report · accuracy and current GPS fix unknown',
                  ),
                ],
                if (node.position?.canProject == true &&
                    widget.onShowMap != null)
                  TextButton.icon(
                    onPressed: () => widget.onShowMap!(node),
                    icon: const Icon(Icons.map_outlined),
                    label: const Text('View on map'),
                  ),
                if (node.position != null && !node.position!.canProject)
                  const Text('Outside the supported map latitude range'),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Text('Observation', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          Text(
            'Last heard by this app: ${heard?.toLocal().toString() ?? 'Not observed this session'}',
          ),
          const SizedBox(height: 8),
          Text(
            'Advertised time (node clock, UTC): ${timestamp(node.advertisedAtSeconds)}',
          ),
          const SizedBox(height: 8),
          Text(
            session.contactIsStored(node.publicKey)
                ? 'Source: connected radio contact list'
                : 'Source: live advertisement; not confirmed in radio contact list',
          ),
          const SizedBox(height: 12),
          const Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              Chip(
                avatar: Icon(Icons.signal_cellular_alt, size: 18),
                label: Text('Signal unavailable'),
              ),
              Chip(
                avatar: Icon(Icons.battery_unknown, size: 18),
                label: Text('Battery unavailable'),
              ),
            ],
          ),
          const Divider(height: 32),
          Text(
            'Network identity',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          SelectableText('Public key: ${node.publicKey}'),
          const SizedBox(height: 12),
          const Text(
            'An advertisement may have been relayed. It does not confirm a direct link, distance, or current delivery. Signal and battery are unavailable.',
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: widget.onRadioDetails,
            icon: const Icon(Icons.router_outlined),
            label: const Text('Radio details'),
          ),
        ],
      ),
    );
  }

  Widget nodeCard(MeshCoreContact node, {required bool wide}) {
    final heard = widget.session.contactHeardAt(node.publicKey);
    final leading = CircleAvatar(
      child: Icon(node.isRepeater ? Icons.cell_tower : Icons.hub_outlined),
    );
    final title = Text(node.name.isEmpty ? 'Unnamed node' : node.name);
    final subtitle = Text(
      'MeshCore · ${node.role}\n'
      '${heard == null ? 'Stored contact · reachability unknown' : 'Advertisement observed this session · reachability unknown'}',
    );
    return Card(
      key: ValueKey('meshcore-node-${node.publicKey}'),
      clipBehavior: Clip.antiAlias,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: wide
                ? ListTile(
                    leading: leading,
                    title: title,
                    subtitle: subtitle,
                    selected: selectedKey == node.publicKey,
                    onTap: () => setState(() => selectedKey = node.publicKey),
                  )
                : ExpansionTile(
                    key: ValueKey('expanded-${node.publicKey}'),
                    leading: leading,
                    title: title,
                    subtitle: subtitle,
                    children: [nodeDetails(node)],
                  ),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 4, right: 4),
            child: IconButton(
              tooltip: _favorites.contains(node.publicKey)
                  ? 'Remove from favorites'
                  : 'Add to favorites',
              isSelected: _favorites.contains(node.publicKey),
              color: Theme.of(context).colorScheme.primary,
              icon: const Icon(Icons.star_border),
              selectedIcon: const Icon(Icons.star),
              onPressed: () => _toggleFavorite(node.publicKey),
            ),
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
                  (!favoritesOnly || _favorites.contains(node.publicKey)) &&
                  ('${node.name} ${node.publicKey} ${node.role}'
                      .toLowerCase()
                      .contains(query.toLowerCase())),
            )
            .toList()
          ..sort((a, b) {
            final aFavorite = _favorites.contains(a.publicKey);
            final bFavorite = _favorites.contains(b.publicKey);
            if (aFavorite != bFavorite) return aFavorite ? -1 : 1;
            if (a.isRepeater != b.isRepeater) return a.isRepeater ? -1 : 1;
            final byName = a.name.toLowerCase().compareTo(b.name.toLowerCase());
            return byName == 0 ? a.publicKey.compareTo(b.publicKey) : byName;
          });
    return LayoutBuilder(
      builder: (context, bounds) {
        final wide = bounds.maxWidth >= 820;
        final matches = nodes.where((node) => node.publicKey == selectedKey);
        final selected = matches.isEmpty ? null : matches.first;
        final inventory = ListView(
          key: const ValueKey('node-inventory-scroll'),
          padding: const EdgeInsets.all(14),
          children: [
            Text(
              'Node inventory',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            const Text(
              'MeshCore contacts and advertisements from your connected radio. Stored entries can be old; nearby nodes appear only when the radio reports them.',
            ),
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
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
                          avatar: const Icon(Icons.star_outline, size: 16),
                          label: const Text('Favorites'),
                          selected: favoritesOnly,
                          onSelected: (value) =>
                              setState(() => favoritesOnly = value),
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
            if (_favoritesError case final error?)
              Text(
                error,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            if (favoritesOnly && _favorites.isEmpty && _favoritesError == null)
              const Text('Star a node to add it to Favorites.'),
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
            if (all.isNotEmpty &&
                nodes.isEmpty &&
                (!favoritesOnly || _favorites.isNotEmpty))
              const Text('No nodes match your search or filter.'),
            for (final node in nodes) nodeCard(node, wide: wide),
            const SizedBox(height: 12),
            const Text(
              'Node details stay in memory for this connection. Refresh reads local radio data without sending an RF probe or changing its contact settings.',
            ),
          ],
        );
        if (!wide) return inventory;
        return Row(
          key: const ValueKey('nodes-desktop-split'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(width: 340, child: inventory),
            const SizedBox(width: 8),
            Expanded(
              child: Card(
                margin: const EdgeInsets.fromLTRB(0, 14, 14, 14),
                child: selected == null
                    ? const Center(
                        child: Padding(
                          padding: EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.hub_outlined, size: 42),
                              SizedBox(height: 12),
                              Text('Select a node'),
                              SizedBox(height: 8),
                              Text(
                                'Identity, observations and reported position appear here.',
                                textAlign: TextAlign.center,
                              ),
                            ],
                          ),
                        ),
                      )
                    : SingleChildScrollView(
                        key: ValueKey('details-${selected.publicKey}'),
                        child: nodeDetails(selected),
                      ),
              ),
            ),
          ],
        );
      },
    );
  }
}
