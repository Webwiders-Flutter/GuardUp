import 'package:flutter_test/flutter_test.dart';
import 'package:guardup/core/extensions/number.extension.dart';

void main() {
  test('toCountBucketText', () {
    const expected = {
      0: '0',
      9: '9',
      10: '10+',
      19: '10+',
      37: '30+',
      99: '90+',
      100: '100+',
      149: '100+',
      150: '150+',
      999: '950+',
      1000: '1k+',
      2999: '2k+',
    };
    expected.forEach(
      (n, text) => expect(n.toCountBucketText, text, reason: '$n'),
    );
  });
}
