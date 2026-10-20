import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:url_launcher/url_launcher.dart';

// The OpenStreetMap tile policy asks apps to identify themselves with their
// real package, so this must match `applicationId` in android/app.
const String _userAgentPackageName = 'com.y4pido.repartidor';

final Uri _copyrightUri = Uri.parse('https://www.openstreetmap.org/copyright');

/// Base map tiles served by openstreetmap.org.
TileLayer osmTileLayer() {
  return TileLayer(
    urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
    userAgentPackageName: _userAgentPackageName,
  );
}

/// "© OpenStreetMap contributors", required by the tile policy on every map
/// that shows OSM tiles. Add it as the last layer so markers do not cover it.
class OsmAttribution extends StatelessWidget {
  const OsmAttribution({super.key});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Align(
      alignment: Alignment.bottomRight,
      child: SafeArea(
        minimum: const EdgeInsets.all(4),
        child: Semantics(
          link: true,
          child: GestureDetector(
            onTap: () =>
                launchUrl(_copyrightUri, mode: LaunchMode.externalApplication),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: colorScheme.surface.withValues(alpha: 0.9),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                child: Text(
                  '© OpenStreetMap contributors',
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
