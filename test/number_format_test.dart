import 'package:flutter_test/flutter_test.dart';
import 'package:sawitq/features/shared/utils/number_format.dart';

void main() {
  test('format ribuan memakai titik dan koma lokal Indonesia', () {
    expect(formatThousands(270000), '270.000');
    expect(formatThousands(1234567.5, decimals: 2), '1.234.567,50');
  });

  test('angka berformat ribuan dapat dikembalikan ke nilai numerik', () {
    expect(parseGroupedNumber('1.234.567,50'), 1234567.5);
    expect(parseGroupedInt('2.147.483'), 2147483);
  });
}
