import 'package:flutter_test/flutter_test.dart';
import 'package:sawitq/features/weather/data/bmkg_weather_service.dart';

void main() {
  test('Parses BMKG location and flattened three-hour forecasts', () {
    final forecast = BmkgWeatherForecast.fromMap({
      'lokasi': {
        'desa': 'Gambir',
        'kecamatan': 'Gambir',
        'kotkab': 'Kota Adm. Jakarta Pusat',
        'provinsi': 'DKI Jakarta',
      },
      'data': [
        {
          'cuaca': [
            [
              {
                'local_datetime': '2026-12-09 08:00:00',
                'analysis_date': '2026-12-09T00:00:00',
                'weather_desc': 'Cerah Berawan',
                't': 30,
                'tp': 0.4,
                'hu': 72,
                'ws': 4.5,
                'image':
                    'https://api-apps.bmkg.go.id/storage/icon/cuaca/cerah.svg',
              },
            ],
            [
              {
                'local_datetime': '2026-12-09 11:00:00',
                'analysis_date': '2026-12-09T00:00:00',
                'weather_desc': 'Hujan Ringan',
                't': 28,
                'tp': 2.1,
                'hu': 88,
                'ws': 2.0,
              },
            ],
          ],
        },
      ],
    });

    expect(forecast.location.village, 'Gambir');
    expect(forecast.location.province, 'DKI Jakarta');
    expect(forecast.points, hasLength(2));
    expect(forecast.points.first.rainfallMm, 0.4);
    expect(forecast.points.last.description, 'Hujan Ringan');
    expect(forecast.analysisDate, DateTime(2026, 12, 9));
  });

  test('Rejects an invalid BMKG response shape', () {
    expect(
      () => BmkgWeatherForecast.fromMap({'lokasi': {}, 'data': []}),
      throwsFormatException,
    );
  });
}
