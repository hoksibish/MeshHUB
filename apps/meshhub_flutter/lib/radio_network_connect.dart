import 'package:material_ui/material_ui.dart';

import 'radio_tcp.dart';

class RadioNetworkConnect extends StatefulWidget {
  const RadioNetworkConnect({
    super.key,
    required this.protocol,
    required this.defaultPort,
    required this.enabled,
    required this.onConnect,
  });
  final String protocol;
  final int defaultPort;
  final bool enabled;
  final Future<void> Function(RadioTcpEndpoint) onConnect;

  @override
  State<RadioNetworkConnect> createState() => _RadioNetworkConnectState();
}

class _RadioNetworkConnectState extends State<RadioNetworkConnect> {
  final host = TextEditingController();
  late final port = TextEditingController(text: widget.defaultPort.toString());
  String? error;
  bool submitting = false;

  @override
  void dispose() {
    host.dispose();
    port.dispose();
    super.dispose();
  }

  Future<void> connect() async {
    if (!widget.enabled || submitting) return;
    try {
      final endpoint = RadioTcpEndpoint(
        host.text,
        int.tryParse(port.text.trim()) ?? 0,
      );
      setState(() {
        error = null;
        submitting = true;
      });
      await widget.onConnect(endpoint);
    } on ArgumentError {
      if (mounted) {
        setState(
          () => error = 'Enter a hostname or IP address and port 1–65535.',
        );
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => error =
              'Network connection failed. Check the radio address and network.',
        );
      }
    } finally {
      if (mounted) setState(() => submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.enabled && !submitting;
    return ExpansionTile(
      key: ValueKey('${widget.protocol}-network-options'),
      tilePadding: EdgeInsets.zero,
      leading: const Icon(Icons.wifi),
      title: Text('Connect ${widget.protocol} over Wi-Fi'),
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                widget.protocol == 'MeshCore'
                    ? 'Requires Wi-Fi-capable companion firmware. Repeater tools also work through this connection.'
                    : 'Requires compatible hardware and firmware. Meshtastic normally disables Bluetooth when Wi-Fi is enabled.',
              ),
              const SizedBox(height: 8),
              const Text(
                'Configure the radio for Wi-Fi first and connect the laptop to the same reachable, trusted network. This connection is unencrypted TCP. Disconnect the current radio before switching.',
              ),
              const SizedBox(height: 8),
              TextField(
                key: ValueKey('${widget.protocol}-network-host'),
                controller: host,
                enabled: enabled,
                autocorrect: false,
                enableSuggestions: false,
                decoration: const InputDecoration(
                  labelText: 'Radio IP address or hostname',
                  hintText: '192.168.1.100',
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                key: ValueKey('${widget.protocol}-network-port'),
                controller: port,
                enabled: enabled,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'TCP port'),
                onSubmitted: (_) => connect(),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                key: ValueKey('${widget.protocol}-network-connect'),
                onPressed: enabled ? connect : null,
                icon: const Icon(Icons.wifi),
                label: Text('Connect ${widget.protocol} via Wi-Fi'),
              ),
              if (error != null)
                Text(
                  error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
