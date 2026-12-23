import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

class RettungspunktePoint {
  final String id;
  final double lat;
  final double lng;

  const RettungspunktePoint({required this.id, required this.lat, required this.lng});
}

class RettungspunkteLayers {
  /// KWF data version of assets/rettungspunkte.csv. Update together with the
  /// asset: it is shown in the attribution the KWF licence requires.
  static const String dataVersion = 'V2.21';

  /// Parse raw CSV string (runs in isolate via compute()).
  /// Expects header: RP_Nr,WGS_Breite,WGS_Laenge
  static List<RettungspunktePoint> parseCsv(String csv) {
    final lines = csv.split('\n');
    final List<RettungspunktePoint> points = [];

    for (int i = 1; i < lines.length; i++) {
      final line = lines[i].trim();
      if (line.isEmpty) continue;

      final parts = line.split(',');
      if (parts.length < 3) continue;

      final id = parts[0].trim();
      final lat = double.tryParse(parts[1].trim());
      final lng = double.tryParse(parts[2].trim());

      if (lat != null && lng != null) {
        points.add(RettungspunktePoint(id: id, lat: lat, lng: lng));
      }
    }

    return points;
  }

  static const Color _orange = Color.fromARGB(255, 255, 140, 0);

  /// Build a CircleLayer with rescue point dots (shown at all zoom levels).
  static CircleLayer buildCircleLayer(List<RettungspunktePoint> points) {
    return CircleLayer(
      circles: points
          .map(
            (p) => CircleMarker(
              point: LatLng(p.lat, p.lng),
              radius: 6,
              color: _orange.withValues(alpha: 0.85),
              borderColor: Colors.white,
              borderStrokeWidth: 1.5,
            ),
          )
          .toList(),
    );
  }

  /// Gap between the point and the label's top edge: dot radius (6) plus
  /// border (1.5) plus a little air, so the label never covers the dot.
  static const double _labelGap = 10;

  /// Build a MarkerLayer with RP_Nr labels (shown at zoom >= 13).
  ///
  /// The label hangs below the dot. The marker box is sized generously and
  /// the label is laid out at its natural height inside it, so the text is
  /// never clipped, also not with a larger system text scale (#529).
  static MarkerLayer buildLabelLayer(List<RettungspunktePoint> points) {
    return MarkerLayer(
      markers: points
          .map(
            (p) => Marker(
              point: LatLng(p.lat, p.lng),
              width: 240,
              height: 70,
              // Marker box sits below the point, its top edge at the point.
              alignment: Alignment.bottomCenter,
              child: IgnorePointer(
                child: Padding(
                  padding: const EdgeInsets.only(top: _labelGap),
                  child: Align(
                    alignment: Alignment.topCenter,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.9),
                        borderRadius: BorderRadius.circular(4),
                        border: Border.all(color: _orange, width: 1),
                      ),
                      child: Text(
                        p.id,
                        style: const TextStyle(
                          fontSize: 14,
                          height: 1.2,
                          fontWeight: FontWeight.bold,
                          color: _orange,
                          decoration: TextDecoration.none,
                        ),
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        softWrap: false,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          )
          .toList(),
    );
  }
}
