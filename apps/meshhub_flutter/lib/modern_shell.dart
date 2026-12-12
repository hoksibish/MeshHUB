import 'package:material_ui/material_ui.dart';

BoxDecoration meshPanelDecoration(
  ColorScheme colors, {
  Color? surface,
  bool featured = false,
}) {
  final base = surface ?? colors.surfaceContainerLow;
  return BoxDecoration(
    borderRadius: BorderRadius.circular(featured ? 22 : 16),
    border: Border.all(color: colors.outlineVariant.withValues(alpha: .7)),
    gradient: LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [
        Color.alphaBlend(
          colors.primary.withValues(alpha: featured ? .16 : .055),
          base,
        ),
        base,
      ],
    ),
  );
}

class MeshWelcomeCard extends StatelessWidget {
  const MeshWelcomeCard({
    required this.connected,
    required this.onConnect,
    required this.onChannels,
    required this.onDashboard,
    super.key,
  });
  final bool connected;
  final VoidCallback onConnect, onChannels, onDashboard;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Container(
      decoration: meshPanelDecoration(colors, featured: true),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              MeshIconBadge(
                icon: Icons.hub_outlined,
                accent: colors.primary,
                size: 23,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Mesh overview',
                  style: theme.textTheme.headlineSmall,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              FilledButton.icon(
                onPressed: onConnect,
                icon: const Icon(Icons.router_outlined, size: 18),
                label: Text(connected ? 'Manage radios' : 'Connect a radio'),
              ),
              OutlinedButton.icon(
                onPressed: onChannels,
                icon: const Icon(Icons.tag, size: 18),
                label: const Text('Open channels'),
              ),
              OutlinedButton.icon(
                onPressed: onDashboard,
                icon: const Icon(Icons.dashboard_outlined, size: 18),
                label: const Text('Radio status'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class MeshIconBadge extends StatelessWidget {
  const MeshIconBadge({
    required this.icon,
    required this.accent,
    this.size = 18,
    super.key,
  });
  final IconData icon;
  final Color accent;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(7),
    decoration: BoxDecoration(
      color: accent.withValues(alpha: .12),
      borderRadius: BorderRadius.circular(10),
    ),
    child: Icon(icon, size: size, color: accent),
  );
}

class MeshSummaryCard extends StatelessWidget {
  const MeshSummaryCard({
    required this.icon,
    required this.value,
    required this.label,
    required this.accent,
    required this.width,
    this.onTap,
    super.key,
  });
  final IconData icon;
  final String value, label;
  final Color accent;
  final double width;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final decoration = meshPanelDecoration(colors);
    return SizedBox(
      width: width,
      child: Material(
        color: Colors.transparent,
        borderRadius: decoration.borderRadius!,
        clipBehavior: Clip.antiAlias,
        child: Ink(
          decoration: decoration,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      MeshIconBadge(icon: icon, accent: accent),
                      const Spacer(),
                      if (onTap != null)
                        Icon(
                          Icons.chevron_right,
                          size: 18,
                          color: colors.onSurfaceVariant,
                        ),
                    ],
                  ),
                  const SizedBox(height: 9),
                  Text(label, style: theme.textTheme.bodySmall),
                  Text(value, style: theme.textTheme.titleLarge),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class MeshActivityEmpty extends StatelessWidget {
  const MeshActivityEmpty({
    required this.connected,
    required this.onAction,
    super.key,
  });
  final bool connected;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
      decoration: meshPanelDecoration(colors),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: colors.secondary.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Icon(
              Icons.forum_outlined,
              size: 22,
              color: colors.secondary,
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            'A conversation starts here',
            style: TextStyle(
              fontSize: 18,
              letterSpacing: -0.4,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            connected ? 'Open a channel to follow your community.' : 'Connect a MeshCore radio to discover channels and receive messages.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: colors.onSurfaceVariant,
              fontSize: 13,
              height: 1.6,
            ),
          ),
          const SizedBox(height: 10),
          TextButton.icon(
            onPressed: onAction,
            icon: const Icon(Icons.arrow_forward, size: 18),
            label: Text(connected ? 'Browse channels' : 'Set up your radio'),
          ),
        ],
      ),
    );
  }
}
