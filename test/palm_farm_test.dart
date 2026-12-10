import 'package:flutter_test/flutter_test.dart';
import 'package:sawitq/features/farms/models/palm_farm.dart';

void main() {
  test('PalmFarm menjumlahkan empat kategori pokok', () {
    final farm = PalmFarm.fromMap({
      'id': 'farm-1',
      'owner_id': 'user-1',
      'member_id': 'member-1',
      'name': 'Kebun Harapan',
      'area_hectares': 3.75,
      'address': 'Desa Makmur',
      'bmkg_adm4_code': '31.71.01.1001',
      'bmkg_location_label':
          'Gambir, Gambir, Kota Administrasi Jakarta Pusat, DKI Jakarta',
      'soil_type': 'peat',
      'planting_year': 2018,
      'normal_count': 120,
      'abnormal_count': 4,
      'sisipan_count': 8,
      'sawit_jantan_count': 2,
      'boundary_geojson': {
        'type': 'Polygon',
        'coordinates': [
          [
            [100.0, -2.0],
            [100.01, -2.0],
            [100.0, -2.0],
          ],
        ],
      },
      'location_latitude': -2.0,
      'location_longitude': 100.0,
      'measured_area_hectares': 2.45,
      'area_measurement_method': 'gps_assisted',
      'created_at': '2026-12-08T10:00:00Z',
    });

    expect(farm.areaHectares, 3.75);
    expect(farm.memberId, 'member-1');
    expect(farm.bmkgAdm4Code, '31.71.01.1001');
    expect(
      farm.bmkgLocationLabel,
      'Gambir, Gambir, Kota Administrasi Jakarta Pusat, DKI Jakarta',
    );
    expect(farm.soilType, 'peat');
    expect(farm.totalPalms, 134);
    expect(farm.sawitJantanCount, 2);
    expect(farm.measuredAreaHectares, 2.45);
    expect(farm.locationLatitude, -2.0);
    expect(farm.locationLongitude, 100.0);
    expect(farm.areaMeasurementMethod, 'gps_assisted');
    expect(
      farm.copyWith(plantingYear: 2020).boundaryGeoJson,
      farm.boundaryGeoJson,
    );
    expect(farm.ageYears, DateTime.now().year - 2018);
  });

  test('PalmFarm mendukung kebun lama tanpa tahun tanam', () {
    final farm = PalmFarm.fromMap({
      'id': 'farm-old',
      'owner_id': 'user-1',
      'name': 'Kebun Lama',
      'area_hectares': 1,
      'address': 'Desa Makmur',
      'planting_year': null,
      'normal_count': 10,
      'abnormal_count': 0,
      'sisipan_count': 0,
      'sawit_jantan_count': 0,
      'created_at': '2020-01-01T00:00:00Z',
    });

    expect(farm.plantingYear, isNull);
    expect(farm.soilType, 'mineral');
    expect(farm.bmkgAdm4Code, isNull);
    expect(farm.bmkgLocationLabel, isNull);
    expect(farm.ageYears, isNull);
    expect(farm.boundaryGeoJson, isNull);
    expect(farm.measuredAreaHectares, isNull);
  });

  test('FarmSisipanBatch menghitung umur dari tahun tanam batch', () {
    final batch = FarmSisipanBatch.fromMap({
      'id': 'batch-1',
      'farm_id': 'farm-1',
      'planted_year': 2022,
      'count': 7,
    });

    expect(batch.count, 7);
    expect(batch.ageYears, DateTime.now().year - 2022);
  });
}
