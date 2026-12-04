/// Base map layers built from the organisation's `maps` settings: the XYZ
/// tile layer, the optional WMS overlay and the attribution. Tiles come only
/// from the configured server; nothing else leaves the deployment.
library;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../core/settings/org_settings.dart';
import '../../core/theme/tokens.dart';

/// Tests set this so maps render without tile layers (no network).
@visibleForTesting
bool debugDisableMapTiles = false;

const _userAgentPackage = 'app.dayflow';

/// Where a map with nothing to show starts (Addis Ababa, zoomed out).
const defaultMapCenter = LatLng(9.03, 38.74);

/// Base tiles, plus the WMS overlay when [wms] is on and configured.
List<Widget> baseMapLayers(MapSettings settings, {bool wms = false}) {
  if (debugDisableMapTiles) return const [];
  return [
    TileLayer(
      urlTemplate: settings.tileUrl,
      maxNativeZoom: settings.maxZoom,
      userAgentPackageName: _userAgentPackage,
    ),
    if (wms && settings.hasWms)
      TileLayer(
        wmsOptions: WMSTileLayerOptions(baseUrl: _wmsBase(settings.wmsUrl!.trim()), layers: settings.wmsLayerList),
        userAgentPackageName: _userAgentPackage,
      ),
  ];
}

/// flutter_map appends `&service=WMS…`, so the base must end in `?` or `&`.
String _wmsBase(String url) {
  if (!url.contains('?')) return '$url?';
  return url.endsWith('?') || url.endsWith('&') ? url : '$url&';
}

/// The tile source's attribution, always visible in the bottom corner.
class MapAttribution extends StatelessWidget {
  const MapAttribution({super.key, required this.settings});

  final MapSettings settings;

  @override
  Widget build(BuildContext context) {
    final text = settings.tileAttribution.trim();
    if (text.isEmpty) return const SizedBox.shrink();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Align(
      alignment: Alignment.bottomRight,
      child: Container(
        key: const ValueKey('map-attribution'),
        margin: const EdgeInsets.all(DfSpacing.xxs),
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        decoration: BoxDecoration(
          color: (isDark ? DfColors.surfaceDark : DfColors.surface).withValues(alpha: 0.85),
          borderRadius: BorderRadius.circular(4),
        ),
        child: Text(text, style: Theme.of(context).textTheme.labelSmall),
      ),
    );
  }
}
