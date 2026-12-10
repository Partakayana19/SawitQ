import 'package:flutter_test/flutter_test.dart';
import 'package:sawitq/features/weather/data/indonesia_region_service.dart';

void main() {
  test('Maps village hierarchy names to the BMKG ADM4 forecast code', () {
    final selection = BmkgRegionSelection.fromVillageDetail({
      'id': '31.71.01.1001',
      'name': 'Gambir',
      'district': {'id': '31.71.01', 'name': 'Gambir'},
      'regency': {'id': '31.71', 'name': 'Kota Administrasi Jakarta Pusat'},
      'province': {'id': '31', 'name': 'Daerah Khusus Ibukota Jakarta'},
    });

    expect(selection.adm4Code, '31.71.01.1001');
    expect(
      selection.label,
      'Gambir, Gambir, Kota Administrasi Jakarta Pusat, Daerah Khusus Ibukota Jakarta',
    );
  });

  test('Rejects village details without the complete parent hierarchy', () {
    expect(
      () => BmkgRegionSelection.fromVillageDetail({
        'id': '31.71.01.1001',
        'name': 'Gambir',
      }),
      throwsFormatException,
    );
  });
}
