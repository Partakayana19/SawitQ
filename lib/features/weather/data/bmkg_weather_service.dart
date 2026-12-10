import 'dart:convert';

import 'package:http/http.dart' as http;

class BmkgWeatherLocation {
  const BmkgWeatherLocation({
    required this.village,
    required this.district,
    required this.city,
    required this.province,
  });

  final String village;
  final String district;
  final String city;
  final String province;

  factory BmkgWeatherLocation.fromMap(Map<String, dynamic> map) =>
      BmkgWeatherLocation(
        village: map['desa'] as String? ?? '',
        district: map['kecamatan'] as String? ?? '',
        city: map['kotkab'] as String? ?? '',
        province: map['provinsi'] as String? ?? '',
      );
}

class BmkgForecastPoint {
  const BmkgForecastPoint({
    required this.localDateTime,
    required this.description,
    required this.temperatureCelsius,
    required this.rainfallMm,
    required this.humidityPercent,
    required this.windSpeedKmh,
    required this.iconUrl,
  });

  final DateTime localDateTime;
  final String description;
  final int? temperatureCelsius;
  final double? rainfallMm;
  final int? humidityPercent;
  final double? windSpeedKmh;
  final String? iconUrl;

  factory BmkgForecastPoint.fromMap(Map<String, dynamic> map) =>
      BmkgForecastPoint(
        localDateTime: DateTime.parse(map['local_datetime'] as String),
        description: map['weather_desc'] as String? ?? 'Tidak diketahui',
        temperatureCelsius: (map['t'] as num?)?.toInt(),
        rainfallMm: (map['tp'] as num?)?.toDouble(),
        humidityPercent: (map['hu'] as num?)?.toInt(),
        windSpeedKmh: (map['ws'] as num?)?.toDouble(),
        iconUrl: map['image'] as String?,
      );
}

class BmkgWeatherForecast {
  const BmkgWeatherForecast({
    required this.location,
    required this.points,
    required this.analysisDate,
  });

  final BmkgWeatherLocation location;
  final List<BmkgForecastPoint> points;
  final DateTime? analysisDate;

  factory BmkgWeatherForecast.fromMap(Map<String, dynamic> map) {
    final locationMap = map['lokasi'];
    final data = map['data'];
    if (locationMap is! Map<String, dynamic> || data is! List || data.isEmpty) {
      throw const FormatException('Format prakiraan BMKG tidak dikenali.');
    }

    final firstData = data.first;
    if (firstData is! Map<String, dynamic>) {
      throw const FormatException('Data prakiraan BMKG tidak lengkap.');
    }
    final groupedForecasts = firstData['cuaca'];
    if (groupedForecasts is! List) {
      throw const FormatException('Daftar prakiraan BMKG tidak tersedia.');
    }

    final points = <BmkgForecastPoint>[];
    String? analysisDateText;
    for (final group in groupedForecasts) {
      if (group is! List) continue;
      for (final item in group) {
        if (item is Map<String, dynamic> && item['local_datetime'] is String) {
          points.add(BmkgForecastPoint.fromMap(item));
          analysisDateText ??= item['analysis_date'] as String?;
        }
      }
    }
    points.sort((a, b) => a.localDateTime.compareTo(b.localDateTime));
    if (points.isEmpty) {
      throw const FormatException('Prakiraan cuaca BMKG kosong.');
    }

    return BmkgWeatherForecast(
      location: BmkgWeatherLocation.fromMap(locationMap),
      points: List.unmodifiable(points),
      analysisDate: analysisDateText == null
          ? null
          : DateTime.tryParse(analysisDateText),
    );
  }
}

class BmkgWeatherService {
  BmkgWeatherService({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  Future<BmkgWeatherForecast> fetchForecast(String adm4Code) async {
    final response = await _client
        .get(
          Uri.https('api.bmkg.go.id', '/publik/prakiraan-cuaca', {
            'adm4': adm4Code,
          }),
        )
        .timeout(const Duration(seconds: 15));
    if (response.statusCode != 200) {
      throw BmkgWeatherException(
        'Layanan BMKG tidak dapat diakses (HTTP ${response.statusCode}).',
      );
    }
    try {
      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is! Map<String, dynamic>) {
        throw const FormatException('Format respons tidak sesuai.');
      }
      return BmkgWeatherForecast.fromMap(decoded);
    } on FormatException catch (error) {
      throw BmkgWeatherException(error.message);
    }
  }

  void close() => _client.close();
}

class BmkgWeatherException implements Exception {
  const BmkgWeatherException(this.message);

  final String message;

  @override
  String toString() => message;
}
