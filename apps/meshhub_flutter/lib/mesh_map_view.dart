import 'dart:async';
import 'dart:io';

import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meshhub_domain/meshcore_protocol.dart';

import 'field_session.dart';
import 'map_sources.dart';
import 'map_network_tiles.dart';
import 'map_workspace.dart';
import 'mbtiles_tile_provider.dart';

class MeshMapView extends StatefulWidget {
  const MeshMapView({
    super.key,
    required this.session,
    required this.workspace,
    this.tileProviderFactory,
  });
  final MeshCoreFieldSession session;
  final MapWorkspace workspace;

  /// Tests can render the real interactive map without contacting providers.
  final TileProvider Function(MapSource)? tileProviderFactory;
  @override
  State<MeshMapView> createState() => _MeshMapViewState();
}

class _MeshMapViewState extends State<MeshMapView> {
  final controller = MapController();
  bool ready = false;
  bool tileProblem = false;
  int tileGeneration = 0;
  Object? _sourceKey;
  TileProvider? _tileProvider;
  MapWorkspace get workspace => widget.workspace;
  List<MeshCoreContact> get nodes => widget.session.contacts
      .where(
        (n) =>
            n.position?.canProject == true &&
            (!workspace.repeatersOnly || n.isRepeater),
      )
      .toList();

  @override
  void initState() {
    super.initState();
    widget.session.addListener(_changed);
    workspace.addListener(_workspaceChanged);
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  void _workspaceChanged() {
    final fitPackage =
        workspace.useOffline &&
        workspace.archive != null &&
        _sourceKey != workspace.archive;
    _changed();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !ready) return;
      controller.move(
        controller.camera.center,
        controller.camera.zoom.clamp(minZoom, maxZoom),
      );
      if (fitPackage && workspace.useOffline && workspace.archive != null) {
        final bounds = workspace.archive!.bounds;
        controller.fitCamera(
          CameraFit.bounds(
            bounds: LatLngBounds(
              LatLng(bounds[1], bounds[0]),
              LatLng(bounds[3], bounds[2]),
            ),
            padding: const EdgeInsets.all(32),
            minZoom: workspace.archive!.minZoom.toDouble(),
            maxZoom: workspace.archive!.maxZoom.toDouble(),
          ),
        );
      }
    });
  }

  @override
  void dispose() {
    widget.session.removeListener(_changed);
    workspace.removeListener(_workspaceChanged);
    controller.dispose();
    super.dispose();
  }

  LatLng point(MeshCoreContact node) =>
      LatLng(node.position!.latitude, node.position!.longitude);
  void fitNodes() {
    if (!ready || nodes.isEmpty) return;
    if (nodes.length == 1) {
      controller.move(
        point(nodes.single),
        12.clamp(minZoom, maxZoom).toDouble(),
      );
    } else {
      controller.fitCamera(
        CameraFit.coordinates(
          coordinates: nodes.map(point).toList(),
          padding: const EdgeInsets.all(48),
          minZoom: minZoom,
          maxZoom: 14.clamp(minZoom, maxZoom).toDouble(),
        ),
      );
    }
  }

  double get minZoom =>
      workspace.useOffline ? workspace.archive?.minZoom.toDouble() ?? 0 : 0;
  double get maxZoom => workspace.useOffline
      ? workspace.archive?.maxZoom.toDouble() ?? 19
      : workspace.source.maxZoom.toDouble();

  void _problem(int generation) {
    if (!mounted || generation != tileGeneration || tileProblem) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && generation == tileGeneration && !tileProblem) {
        setState(() => tileProblem = true);
      }
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  Future<void> _openLink(String url) async {
    try {
      await Process.start('xdg-open', [url], mode: ProcessStartMode.detached);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Could not open the browser. Copy the source URL from Map credits.',
            ),
          ),
        );
      }
    }
  }

  void credits() => showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Map credits'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SelectableText(
              workspace.useOffline
                  ? workspace.archive!.attribution
                  : workspace.source.attribution,
            ),
            const SizedBox(height: 12),
            const SelectableText(
              'OpenStreetMap data: ODbL\nhttps://www.openstreetmap.org/copyright\n\nOpenTopoMap cartography: CC BY-SA 3.0\nhttps://opentopomap.org/about',
            ),
            const SizedBox(height: 12),
            const Text(
              'Online providers receive the viewed map area and your network address. Radio names, keys and messages are not sent. Public tiles have no availability guarantee. Offline packages use their publisher’s license. Topo imagery is not elevation data or an RF coverage calculation.',
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => _openLink('https://www.openstreetmap.org/copyright'),
          child: const Text('OpenStreetMap license'),
        ),
        TextButton(
          onPressed: () => _openLink('https://opentopomap.org/about'),
          child: const Text('OpenTopoMap license'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Close'),
        ),
      ],
    ),
  );

  void showNode(MeshCoreContact node) => showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(node.name.isEmpty ? 'Unnamed node' : node.name),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('MeshCore · ${node.role}'),
            const SizedBox(height: 8),
            Text(
              'Reported position: ${node.position!.latitude.toStringAsFixed(6)}, ${node.position!.longitude.toStringAsFixed(6)}',
            ),
            Text(
              'Advertised time (node clock): ${node.advertisedAtSeconds == 0 ? 'Unknown' : DateTime.fromMillisecondsSinceEpoch(node.advertisedAtSeconds * 1000, isUtc: true).toIso8601String()}',
            ),
            Text(
              'Observed by this app: ${widget.session.contactHeardAt(node.publicKey)?.toLocal().toString() ?? 'Stored contact; not observed this session'}',
            ),
            const SizedBox(height: 8),
            const Text(
              'Source: connected radio contact/advertisement. The position can be old or manually configured; its accuracy is unknown. This pin does not confirm current location, a direct link or coverage.',
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Close'),
        ),
      ],
    ),
  );

  Future<void> goTo() async {
    final input = TextEditingController();
    String? error;
    final result = await showDialog<LatLng>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Go to coordinates'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Move the map without changing a radio or assigning a node position.',
              ),
              const SizedBox(height: 12),
              TextField(
                controller: input,
                autofocus: true,
                decoration: InputDecoration(
                  labelText: 'Latitude, longitude',
                  hintText: 'Example: 48.8584, 2.2945',
                  errorText: error,
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                final target = parseMapCoordinate(input.text);
                if (target == null) {
                  setDialogState(
                    () => error = 'Use latitude ±85.0511 and longitude ±180.',
                  );
                  return;
                }
                Navigator.pop(context, target);
              },
              child: const Text('Go'),
            ),
          ],
        ),
      ),
    );
    // Let the route's text field finish its closing animation before disposal.
    await Future<void>.delayed(const Duration(milliseconds: 300));
    input.dispose();
    if (result != null && mounted && ready) {
      controller.move(result, 12.clamp(minZoom, maxZoom).toDouble());
    }
  }

  Future<void> offlineDialog() async {
    final path = TextEditingController(), attribution = TextEditingController();
    final result = await showDialog<List<String>>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Open offline map'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Open a licensed raster MBTiles package (PNG, JPEG or WebP). It stays in place and is read only. Street or topo packages can cover any region. No tiles are downloaded.',
              ),
              const SizedBox(height: 12),
              TextField(
                controller: path,
                decoration: InputDecoration(
                  labelText: 'Absolute .mbtiles path',
                  suffixIcon: IconButton(
                    tooltip: 'Browse map packages',
                    icon: const Icon(Icons.folder_open),
                    onPressed: () async {
                      try {
                        final result = await Process.run('zenity', [
                          '--file-selection',
                          '--title=Open offline map',
                          '--file-filter=MBTiles | *.mbtiles',
                        ]);
                        if (context.mounted && result.exitCode == 0) {
                          path.text = (result.stdout as String).trim();
                        }
                      } catch (_) {
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'File picker unavailable. Paste the package path instead.',
                              ),
                            ),
                          );
                        }
                      }
                    },
                  ),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: attribution,
                decoration: const InputDecoration(
                  labelText: 'Publisher attribution (if absent in package)',
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.pop(context, [path.text, attribution.text]),
            child: const Text('Open package'),
          ),
        ],
      ),
    );
    await Future<void>.delayed(const Duration(milliseconds: 300));
    path.dispose();
    attribution.dispose();
    if (result != null && mounted) {
      await workspace.openOffline(result[0], attribution: result[1]);
    }
  }

  Future<void> customDialog() async {
    final url = TextEditingController(text: workspace.customSource?.url ?? ''),
        attribution = TextEditingController(
          text: workspace.customSource?.attribution ?? '',
        ),
        zoom = TextEditingController(
          text: '${workspace.customSource?.maxZoom ?? 19}',
        );
    String? error;
    final result = await showDialog<MapSource>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Configure map source'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Use your organization’s HTTPS raster XYZ provider or self-hosted server. Check its usage terms; settings stay in this session.',
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: url,
                  decoration: const InputDecoration(
                    labelText: 'Tile URL with {z}/{x}/{y}',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: attribution,
                  decoration: const InputDecoration(
                    labelText: 'Required source attribution',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: zoom,
                  decoration: const InputDecoration(
                    labelText: 'Maximum zoom (0–22)',
                  ),
                ),
                if (error != null) Text(error!),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                try {
                  Navigator.pop(
                    context,
                    MapSource.custom(
                      url: url.text,
                      attribution: attribution.text,
                      maxZoom: int.tryParse(zoom.text) ?? -1,
                    ),
                  );
                } on FormatException catch (e) {
                  setDialogState(() => error = e.message.toString());
                }
              },
              child: const Text('Use source'),
            ),
          ],
        ),
      ),
    );
    await Future<void>.delayed(const Duration(milliseconds: 300));
    url.dispose();
    attribution.dispose();
    zoom.dispose();
    if (result != null && mounted) {
      workspace.customSource = result;
      workspace.selectSource(result);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final all = widget.session.contacts;
    final visible = nodes;
    final unlocated = all.where((n) => n.position?.canProject != true).length;
    final sourceKey = workspace.useOffline
        ? workspace.archive
        : workspace.onlineEnabled
        ? workspace.source
        : null;
    if (_sourceKey != sourceKey) {
      _sourceKey = sourceKey;
      tileProblem = false;
      tileGeneration++;
      final generation = tileGeneration;
      _tileProvider = workspace.useOffline
          ? MbTilesTileProvider(
              workspace.archive!,
              onUnavailable: () => _problem(generation),
            )
          : workspace.onlineEnabled
          ? widget.tileProviderFactory?.call(workspace.source) ??
                MapNetworkTiles(
                  custom: workspace.source.id == 'custom',
                  onUnavailable: () => _problem(generation),
                )
          : null;
    }
    final generation = tileGeneration;
    final credit = workspace.useOffline
        ? workspace.archive!.attribution
        : workspace.source.attribution;
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              for (final source in [
                MapSource.streets,
                MapSource.topo,
                ?workspace.customSource,
              ])
                ChoiceChip(
                  label: Text(source.label),
                  selected: !workspace.useOffline && workspace.source == source,
                  onSelected: (_) => workspace.selectSource(source),
                ),
              if (workspace.archive != null)
                ChoiceChip(
                  label: const Text('Offline package'),
                  selected: workspace.useOffline,
                  onSelected: (_) => workspace.selectOffline(),
                ),
              FilterChip(
                label: const Text('Repeaters only'),
                selected: workspace.repeatersOnly,
                onSelected: workspace.setRepeatersOnly,
              ),
              OutlinedButton.icon(
                onPressed: visible.isEmpty ? null : fitNodes,
                icon: const Icon(Icons.center_focus_strong),
                label: const Text('Fit nodes'),
              ),
              PopupMenuButton<String>(
                tooltip: 'Map options',
                onSelected: (value) {
                  switch (value) {
                    case 'coordinates':
                      unawaited(goTo());
                    case 'offline':
                      unawaited(offlineDialog());
                    case 'custom':
                      unawaited(customDialog());
                    case 'remove':
                      unawaited(workspace.removeOffline());
                    case 'credits':
                      credits();
                  }
                },
                itemBuilder: (_) => [
                  const PopupMenuItem(
                    value: 'coordinates',
                    child: Text('Go to coordinates'),
                  ),
                  const PopupMenuItem(
                    value: 'offline',
                    child: Text('Open offline map'),
                  ),
                  const PopupMenuItem(
                    value: 'custom',
                    child: Text('Configure map source'),
                  ),
                  if (workspace.archive != null)
                    const PopupMenuItem(
                      value: 'remove',
                      child: Text('Close offline package'),
                    ),
                  const PopupMenuItem(
                    value: 'credits',
                    child: Text('Map credits'),
                  ),
                ],
              ),
            ],
          ),
        ),
        if (!workspace.useOffline)
          SwitchListTile(
            dense: true,
            title: const Text('Online map tiles'),
            subtitle: const Text(
              'Shares the viewed area with the selected provider. Node identities stay local.',
            ),
            value: workspace.onlineEnabled,
            onChanged: workspace.setOnline,
          ),
        if (workspace.loading) const LinearProgressIndicator(),
        if (workspace.error != null)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text(
              workspace.error!,
              style: TextStyle(color: colors.error),
            ),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          child: Text(
            '${visible.length} mapped · $unlocated without a usable position · MeshCore\n'
            '${workspace.useOffline
                ? 'Offline: ${workspace.archive!.name}'
                : workspace.onlineEnabled
                ? workspace.source.label
                : 'Online tiles off — enable above or open an offline package'}',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ),
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: Stack(
              children: [
                FlutterMap(
                  mapController: controller,
                  options: MapOptions(
                    initialCenter: workspace.pendingFocus ?? workspace.center,
                    initialZoom: workspace.zoom.clamp(minZoom, maxZoom),
                    minZoom: minZoom,
                    maxZoom: maxZoom,
                    backgroundColor: colors.surfaceContainerHighest,
                    interactionOptions: const InteractionOptions(
                      flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
                    ),
                    onPositionChanged: (camera, _) {
                      workspace.center = camera.center;
                      workspace.zoom = camera.zoom;
                    },
                    onMapReady: () {
                      ready = true;
                      WidgetsBinding.instance.addPostFrameCallback((_) {
                        if (!mounted) return;
                        if (workspace.pendingFocus != null) {
                          final target = workspace.pendingFocus!;
                          workspace.pendingFocus = null;
                          controller.move(
                            target,
                            12.clamp(minZoom, maxZoom).toDouble(),
                          );
                        } else if (!workspace.useOffline &&
                            workspace.zoom == 2 &&
                            workspace.center == const LatLng(20, 0)) {
                          fitNodes();
                        }
                      });
                    },
                  ),
                  children: [
                    if (workspace.useOffline)
                      TileLayer(
                        key: ValueKey((workspace.archive, generation)),
                        minNativeZoom: workspace.archive!.minZoom,
                        maxNativeZoom: workspace.archive!.maxZoom,
                        panBuffer: 0,
                        keepBuffer: 0,
                        tileDisplay: const TileDisplay.instantaneous(),
                        tileProvider: _tileProvider,
                      )
                    else if (workspace.onlineEnabled)
                      TileLayer(
                        key: ValueKey((workspace.source, generation)),
                        urlTemplate: workspace.source.url,
                        maxNativeZoom: workspace.source.maxZoom,
                        panBuffer: 0,
                        keepBuffer: 0,
                        tileProvider: _tileProvider,
                        userAgentPackageName: 'MeshHUB/0.1 (+https://github.com/hoksibish/MeshHUB)',
                        tileDisplay: const TileDisplay.instantaneous(),
                        errorTileCallback: (_, _, _) => _problem(generation),
                      ),
                    MarkerLayer(
                      markers: [
                        for (final node in visible)
                          Marker(
                            point: point(node),
                            width: 44,
                            height: 44,
                            child: Tooltip(
                              message:
                                  '${node.name.isEmpty ? 'Unnamed node' : node.name} · ${node.role}',
                              child: IconButton(
                                style: IconButton.styleFrom(
                                  backgroundColor: colors.surface,
                                  foregroundColor: node.isRepeater
                                      ? colors.primary
                                      : colors.secondary,
                                ),
                                onPressed: () => showNode(node),
                                icon: Icon(
                                  node.isRepeater
                                      ? Icons.cell_tower
                                      : Icons.location_on,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                    Align(
                      alignment: Alignment.bottomLeft,
                      child: Padding(
                        padding: const EdgeInsets.all(8),
                        child: SizedBox(
                          width: 180,
                          height: 38,
                          child: ColoredBox(
                            color: colors.surface,
                            child: Scalebar(
                              alignment: Alignment.centerLeft,
                              textStyle: TextStyle(
                                color: colors.onSurface,
                                fontFamily: 'Roboto',
                                fontSize: 11,
                              ),
                              lineColor: colors.onSurface,
                              padding: const EdgeInsets.all(8),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                if (!workspace.useOffline &&
                    !workspace.onlineEnabled &&
                    visible.isEmpty)
                  Center(
                    child: Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.map_outlined, size: 32),
                            const SizedBox(height: 8),
                            const Text('Choose a map background'),
                            const SizedBox(height: 12),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              alignment: WrapAlignment.center,
                              children: [
                                FilledButton(
                                  onPressed: () => workspace.setOnline(true),
                                  child: const Text('Enable online tiles'),
                                ),
                                OutlinedButton(
                                  onPressed: offlineDialog,
                                  child: const Text('Open offline package'),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                Positioned(
                  top: 12,
                  right: 12,
                  child: Column(
                    children: [
                      FloatingActionButton.small(
                        heroTag: 'map-zoom-in',
                        backgroundColor: colors.surface,
                        foregroundColor: colors.onSurface,
                        tooltip: 'Zoom in',
                        onPressed: () {
                          if (ready) {
                            controller.move(
                              controller.camera.center,
                              (controller.camera.zoom + 1).clamp(
                                minZoom,
                                maxZoom,
                              ),
                            );
                          }
                        },
                        child: const Icon(Icons.add),
                      ),
                      const SizedBox(height: 8),
                      FloatingActionButton.small(
                        heroTag: 'map-zoom-out',
                        backgroundColor: colors.surface,
                        foregroundColor: colors.onSurface,
                        tooltip: 'Zoom out',
                        onPressed: () {
                          if (ready) {
                            controller.move(
                              controller.camera.center,
                              (controller.camera.zoom - 1).clamp(
                                minZoom,
                                maxZoom,
                              ),
                            );
                          }
                        },
                        child: const Icon(Icons.remove),
                      ),
                    ],
                  ),
                ),
                if (tileProblem)
                  Positioned(
                    top: 12,
                    left: 12,
                    right: 74,
                    child: Card(
                      child: Padding(
                        padding: const EdgeInsets.all(8),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              workspace.useOffline
                                  ? 'Some tiles are absent or unreadable. Check package coverage and zoom. No network fallback is used.'
                                  : 'Some map tiles could not load. Check connectivity or select another source.',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                            TextButton(
                              onPressed: () =>
                                  setState(() => _sourceKey = Object()),
                              child: const Text('Retry tiles'),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        if (workspace.useOffline || workspace.onlineEnabled)
          InkWell(
            onTap: credits,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 6, 12, 6),
              child: Text(
                credit,
                style: Theme.of(context).textTheme.labelSmall,
              ),
            ),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
          child: Text(
            'Pins are reported positions, not verified live locations or coverage. Meshtastic positions and terrain/RF analysis are not available yet.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ),
      ],
    );
    return LayoutBuilder(
      builder: (context, constraints) => constraints.maxHeight < 480
          ? SingleChildScrollView(child: SizedBox(height: 700, child: content))
          : content,
    );
  }
}
