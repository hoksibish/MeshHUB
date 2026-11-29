import 'package:latlong2/latlong.dart';

/// Raster XYZ source definitions are separate from radio and message adapters.
class MapSource {
  const MapSource({
    required this.id,
    required this.label,
    required this.url,
    required this.attribution,
    required this.creditUrl,
    required this.maxZoom,
  });
  final String id, label, url, attribution, creditUrl;
  final int maxZoom;

  static const streets = MapSource(
    id: 'streets',
    label: 'Streets',
    url: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
    attribution: '© OpenStreetMap contributors',
    creditUrl: 'https://www.openstreetmap.org/copyright',
    maxZoom: 19,
  );
  static const topo = MapSource(
    id: 'topo',
    label: 'Topographic',
    url: 'https://a.tile.opentopomap.org/{z}/{x}/{y}.png',
    attribution:
        '© OpenStreetMap contributors · SRTM | © OpenTopoMap (CC BY-SA 3.0)',
    creditUrl: 'https://opentopomap.org/about',
    maxZoom: 17,
  );

  factory MapSource.custom({
    required String url,
    required String attribution,
    required int maxZoom,
  }) {
    final value = url.trim();
    final uri = Uri.tryParse(
      value
          .replaceAll('{z}', '0')
          .replaceAll('{x}', '0')
          .replaceAll('{y}', '0'),
    );
    if (uri == null ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty ||
        !(uri.scheme == 'https' ||
            (uri.scheme == 'http' &&
                [
                  'localhost',
                  '127.0.0.1',
                  '[::1]',
                  '::1',
                ].contains(uri.host))) ||
        !['{z}', '{x}', '{y}'].every(value.contains) ||
        value
            .replaceAll('{z}', '')
            .replaceAll('{x}', '')
            .replaceAll('{y}', '')
            .contains(RegExp(r'[{}]')) ||
        attribution.trim().isEmpty ||
        attribution.length > 2000 ||
        value.length > 4096 ||
        maxZoom < 0 ||
        maxZoom > 22) {
      throw const FormatException(
        'Enter an HTTPS XYZ URL with {z}, {x}, {y}, attribution, and maximum zoom 0–22. Localhost may use HTTP.',
      );
    }
    return MapSource(
      id: 'custom',
      label: 'Custom source',
      url: value,
      attribution: attribution.trim(),
      creditUrl: '',
      maxZoom: maxZoom,
    );
  }
}

/// Manual navigation is a viewport choice, never a node-location assignment.
LatLng? parseMapCoordinate(String input) {
  final parts = input.split(',');
  if (parts.length != 2) return null;
  final lat = double.tryParse(parts[0].trim()),
      lon = double.tryParse(parts[1].trim());
  if (lat == null ||
      lon == null ||
      !lat.isFinite ||
      !lon.isFinite ||
      lat.abs() > 85.0511287798066 ||
      lon.abs() > 180) {
    return null;
  }
  return LatLng(lat, lon);
}
