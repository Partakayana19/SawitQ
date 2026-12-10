import 'dart:convert';

import 'package:http/http.dart' as http;

class IndonesiaRegion {
  const IndonesiaRegion({required this.id, required this.name});

  final String id;
  final String name;

  factory IndonesiaRegion.fromMap(Map<String, dynamic> map) =>
      IndonesiaRegion(id: map['id'] as String, name: map['name'] as String);
}

class BmkgRegionSelection {
  const BmkgRegionSelection({
    required this.province,
    required this.regency,
    required this.district,
    required this.village,
  });

  final IndonesiaRegion province;
  final IndonesiaRegion regency;
  final IndonesiaRegion district;
  final IndonesiaRegion village;

  String get adm4Code => village.id;
  String get label =>
      '${village.name}, ${district.name}, ${regency.name}, ${province.name}';

  factory BmkgRegionSelection.fromVillageDetail(Map<String, dynamic> map) {
    final province = map['province'];
    final regency = map['regency'];
    final district = map['district'];
    if (province is! Map<String, dynamic> ||
        regency is! Map<String, dynamic> ||
        district is! Map<String, dynamic>) {
      throw const FormatException('Hierarki wilayah desa tidak lengkap.');
    }
    return BmkgRegionSelection(
      province: IndonesiaRegion.fromMap(province),
      regency: IndonesiaRegion.fromMap(regency),
      district: IndonesiaRegion.fromMap(district),
      village: IndonesiaRegion.fromMap(map),
    );
  }
}

class IndonesiaRegionService {
  IndonesiaRegionService({http.Client? client})
    : _client = client ?? http.Client();

  static const _baseUrl = 'www.emsifa.com';
  static const _basePath = '/api-wilayah-indonesia/v2';
  final Map<String, Future<List<IndonesiaRegion>>> _cache = {};
  final http.Client _client;

  Future<List<IndonesiaRegion>> fetchProvinces() =>
      _fetchList('/provinces.json');

  Future<List<IndonesiaRegion>> fetchRegencies(String provinceId) =>
      _fetchList('/regencies/$provinceId.json');

  Future<List<IndonesiaRegion>> fetchDistricts(String regencyId) =>
      _fetchList('/districts/$regencyId.json');

  Future<List<IndonesiaRegion>> fetchVillages(String districtId) =>
      _fetchList('/villages/$districtId.json');

  Future<BmkgRegionSelection> fetchVillageDetail(String villageId) async {
    final response = await _get('$_basePath/villages/$villageId.json');
    final decoded = _decode(response);
    final data = decoded['data'];
    if (data is! Map<String, dynamic>) {
      throw const FormatException('Detail desa tidak tersedia.');
    }
    return BmkgRegionSelection.fromVillageDetail(data);
  }

  Future<List<IndonesiaRegion>> _fetchList(String path) async {
    final key = '$_basePath$path';
    final cached = _cache[key];
    if (cached != null) return cached;

    final Future<List<IndonesiaRegion>> request = () async {
      final response = await _get(key);
      final decoded = _decode(response);
      final data = decoded['data'];
      if (data is! List) {
        throw const FormatException('Daftar wilayah tidak tersedia.');
      }
      return List<IndonesiaRegion>.unmodifiable(
        data.whereType<Map<String, dynamic>>().map(IndonesiaRegion.fromMap),
      );
    }();
    _cache[key] = request;
    try {
      return await request;
    } catch (_) {
      _cache.remove(key);
      rethrow;
    }
  }

  Future<http.Response> _get(String path) async {
    final response = await _client
        .get(Uri.https(_baseUrl, path))
        .timeout(const Duration(seconds: 15));
    if (response.statusCode != 200) {
      throw IndonesiaRegionException(
        'Data wilayah belum dapat dimuat (HTTP ${response.statusCode}).',
      );
    }
    return response;
  }

  Map<String, dynamic> _decode(http.Response response) {
    final decoded = jsonDecode(utf8.decode(response.bodyBytes));
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Format data wilayah tidak dikenali.');
    }
    return decoded;
  }

  void close() => _client.close();
}

class IndonesiaRegionException implements Exception {
  const IndonesiaRegionException(this.message);

  final String message;

  @override
  String toString() => message;
}
