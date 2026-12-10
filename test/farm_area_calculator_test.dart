import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:sawitq/features/farms/utils/farm_area_calculator.dart';

void main() {
  test('returns zero for fewer than three boundary points', () {
    expect(FarmAreaCalculator.hectares(const [LatLng(0, 0), LatLng(0, 1)]), 0);
  });

  test('calculates a small rectangular boundary in hectares', () {
    const boundary = [
      LatLng(0, 0),
      LatLng(0, 0.001),
      LatLng(0.001, 0.001),
      LatLng(0.001, 0),
    ];

    expect(FarmAreaCalculator.hectares(boundary), closeTo(1.236, 0.01));
  });

  test('area is independent of polygon winding direction', () {
    const clockwise = [
      LatLng(-1, 100),
      LatLng(-1, 100.002),
      LatLng(-1.002, 100.002),
      LatLng(-1.002, 100),
    ];
    final reversed = clockwise.reversed.toList();

    expect(
      FarmAreaCalculator.squareMeters(reversed),
      closeTo(FarmAreaCalculator.squareMeters(clockwise), 0.01),
    );
  });
}
