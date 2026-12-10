import 'dart:math' as math;

import 'package:latlong2/latlong.dart';

class FarmAreaCalculator {
  static const earthRadiusMeters = 6371008.8;

  /// Spherical polygon area for the small boundary rings used by farm plots.
  static double squareMeters(List<LatLng> points) {
    if (points.length < 3) return 0;

    var sum = 0.0;
    for (var index = 0; index < points.length; index++) {
      final current = points[index];
      final next = points[(index + 1) % points.length];
      final currentLat = _radians(current.latitude);
      final nextLat = _radians(next.latitude);
      var longitudeDelta = _radians(next.longitude - current.longitude);
      if (longitudeDelta > math.pi) longitudeDelta -= 2 * math.pi;
      if (longitudeDelta < -math.pi) longitudeDelta += 2 * math.pi;
      sum += longitudeDelta * (2 + math.sin(currentLat) + math.sin(nextLat));
    }
    return (sum * earthRadiusMeters * earthRadiusMeters / 2).abs();
  }

  static double hectares(List<LatLng> points) => squareMeters(points) / 10000;

  static double _radians(double degrees) => degrees * math.pi / 180;
}
