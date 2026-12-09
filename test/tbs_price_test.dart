import 'package:flutter_test/flutter_test.dart';
import 'package:sawitq/features/pricing/models/tbs_price.dart';

void main() {
  test('harga TBS memetakan sumber, wilayah, nominal, dan tanggal efektif', () {
    final price = TbsPrice.fromMap({
      'id': 'price-1',
      'source': 'disbun',
      'publisher_id': 'owner-1',
      'price_per_kg': '3250.50',
      'region': 'Kabupaten Sawit',
      'effective_date': '2026-12-08',
      'note': 'Periode minggu ini',
      'created_at': '2026-12-08T07:00:00Z',
    });

    expect(price.source, TbsPriceSource.disbun);
    expect(price.pricePerKg, 3250.5);
    expect(price.region, 'Kabupaten Sawit');
    expect(price.effectiveDate, DateTime(2026, 12, 8));
  });
}
