import 'package:flutter_test/flutter_test.dart';
import 'package:guardup/core/extensions/datetime.extension.dart';
import 'package:guardup/core/utils/banner_spec.dart';

void main() {
  test('a banner is 16:9 and at least 1280 x 720', () {
    expect(BannerSpec.fits(1280, 720), isTrue);
    expect(BannerSpec.fits(2048, 1151), isTrue);
    expect(BannerSpec.fits(1279, 719), isFalse);
    expect(BannerSpec.fits(1920, 1440), isFalse);
  });

  test('run days count both ends, across a month', () {
    final start = DateTime(2026, 12, 30);

    expect(start.daysThrough(start), 1);
    expect(start.daysThrough(DateTime(2027, 1, 2)), 4);
  });
}
