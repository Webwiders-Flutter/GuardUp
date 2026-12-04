import 'package:flutter_test/flutter_test.dart';
import 'package:guardup/core/extensions/geo_point.extension.dart';
import 'package:guardup/shared/models/geo_point.model.dart';

void main() {
  test('distanceKmTo is ~0 for the same point', () {
    const p = GeoPoint(40.0, -74.0);
    expect(p.distanceKmTo(p), closeTo(0, 1e-9));
  });

  test('distanceKmTo matches a known distance (London → Paris ≈ 343 km)', () {
    const london = GeoPoint(51.5074, -0.1278);
    const paris = GeoPoint(48.8566, 2.3522);
    expect(london.distanceKmTo(paris), closeTo(343.5, 2));
    expect(
      paris.distanceKmTo(london),
      closeTo(london.distanceKmTo(paris), 1e-9),
    );
  });

  test('toDistanceKmText', () {
    expect(0.4.toDistanceKmText, '<1');
    expect(3.24.toDistanceKmText, '3.2');
    expect(18.6.toDistanceKmText, '19');
  });
}
