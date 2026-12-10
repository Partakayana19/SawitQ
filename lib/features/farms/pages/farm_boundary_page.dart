import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../theme/sawitq_theme.dart';
import '../data/farm_repository.dart';
import '../models/palm_farm.dart';
import '../utils/farm_area_calculator.dart';

class FarmBoundaryPage extends StatefulWidget {
  const FarmBoundaryPage({required this.farm, super.key});

  final PalmFarm farm;

  @override
  State<FarmBoundaryPage> createState() => _FarmBoundaryPageState();
}

class _FarmBoundaryPageState extends State<FarmBoundaryPage> {
  final MapController _mapController = MapController();
  late final FarmRepository _repository;
  late final List<LatLng> _points;
  StreamSubscription<Position>? _positionSubscription;
  double? _lastAccuracy;
  bool _isTracking = false;
  bool _isSaving = false;
  bool _usedGps = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _repository = FarmRepository(Supabase.instance.client);
    _points = _loadPoints(widget.farm.boundaryGeoJson);
  }

  @override
  void dispose() {
    _positionSubscription?.cancel();
    _mapController.dispose();
    super.dispose();
  }

  List<LatLng> _loadPoints(Map<String, dynamic>? geoJson) {
    final coordinates = geoJson?['coordinates'];
    if (coordinates is! List ||
        coordinates.isEmpty ||
        coordinates.first is! List) {
      return [];
    }
    final points = (coordinates.first as List)
        .whereType<List>()
        .where((pair) => pair.length >= 2)
        .map((pair) {
          final longitude = (pair[0] as num).toDouble();
          final latitude = (pair[1] as num).toDouble();
          return LatLng(latitude, longitude);
        })
        .toList();
    if (points.length > 1 &&
        points.first.latitude == points.last.latitude &&
        points.first.longitude == points.last.longitude) {
      points.removeLast();
    }
    return points;
  }

  double get _areaHectares => FarmAreaCalculator.hectares(_points);

  LatLng get _initialCenter {
    if (widget.farm.locationLatitude != null &&
        widget.farm.locationLongitude != null) {
      return LatLng(
        widget.farm.locationLatitude!,
        widget.farm.locationLongitude!,
      );
    }
    if (_points.isNotEmpty) return _points.first;
    return const LatLng(-2.5, 118);
  }

  void _addPoint(LatLng point) {
    setState(() {
      _points.add(point);
      _error = null;
    });
  }

  Future<LocationPermission> _ensureLocationPermission() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw StateError('Aktifkan layanan lokasi/GPS pada perangkat.');
    }
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      throw StateError(
        'Izin lokasi belum diberikan. Periksa pengaturan perangkat.',
      );
    }
    return permission;
  }

  Future<void> _addCurrentLocation() async {
    try {
      await _ensureLocationPermission();
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.best,
          timeLimit: Duration(seconds: 20),
        ),
      );
      final point = LatLng(position.latitude, position.longitude);
      _addPoint(point);
      _mapController.move(point, 17);
      setState(() {
        _lastAccuracy = position.accuracy;
        _usedGps = true;
      });
      if (position.accuracy > 15) {
        _showMessage(
          'Akurasi GPS sekitar ${position.accuracy.toStringAsFixed(0)} m; titik dapat kurang presisi.',
        );
      }
    } catch (error) {
      if (mounted) {
        setState(
          () => _error = error.toString().replaceFirst('Bad state: ', ''),
        );
      }
    }
  }

  Future<void> _toggleTracking() async {
    if (_isTracking) {
      await _positionSubscription?.cancel();
      if (mounted) setState(() => _isTracking = false);
      return;
    }
    try {
      await _ensureLocationPermission();
      final stream = Geolocator.getPositionStream(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.bestForNavigation,
          distanceFilter: 3,
        ),
      );
      setState(() {
        _isTracking = true;
        _usedGps = true;
        _error = null;
      });
      _positionSubscription = stream.listen(
        (position) {
          if (position.accuracy > 20) {
            setState(() => _lastAccuracy = position.accuracy);
            return;
          }
          final point = LatLng(position.latitude, position.longitude);
          if (_points.isEmpty ||
              Geolocator.distanceBetween(
                    _points.last.latitude,
                    _points.last.longitude,
                    point.latitude,
                    point.longitude,
                  ) >=
                  3) {
            _addPoint(point);
            _mapController.move(point, 17);
          }
          setState(() => _lastAccuracy = position.accuracy);
        },
        onError: (Object error) {
          if (mounted) {
            setState(() {
              _isTracking = false;
              _error = 'GPS berhenti: $error';
            });
          }
        },
      );
    } catch (error) {
      if (mounted) {
        setState(
          () => _error = error.toString().replaceFirst('Bad state: ', ''),
        );
      }
    }
  }

  Future<void> _save() async {
    if (_points.length < 3 || _areaHectares <= 0) {
      setState(
        () => _error = 'Tambahkan minimal 3 titik yang membentuk batas kebun.',
      );
      return;
    }
    if (_isTracking) await _toggleTracking();
    final center = _centroid(_points);
    final closedRing = [..._points, _points.first];
    final polygon = <String, dynamic>{
      'type': 'Polygon',
      'coordinates': [
        closedRing.map((point) => [point.longitude, point.latitude]).toList(),
      ],
    };
    setState(() => _isSaving = true);
    try {
      await _repository.updateFarmBoundary(
        farmId: widget.farm.id,
        boundaryGeoJson: polygon,
        latitude: center.latitude,
        longitude: center.longitude,
        measuredAreaHectares: _areaHectares,
        method: _usedGps ? 'gps_assisted' : 'map_trace',
      );
      if (mounted) Navigator.of(context).pop(true);
    } catch (error) {
      if (mounted) {
        setState(() {
          _isSaving = false;
          _error = 'Gagal menyimpan: $error';
        });
      }
    }
  }

  LatLng _centroid(List<LatLng> points) => LatLng(
    points.map((point) => point.latitude).reduce((a, b) => a + b) /
        points.length,
    points.map((point) => point.longitude).reduce((a, b) => a + b) /
        points.length,
  );

  void _showMessage(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final measuredPoints = _points.length >= 3;
    final area = _areaHectares;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Lokasi & ukur luas'),
        actions: [
          IconButton(
            tooltip: 'Batalkan titik terakhir',
            onPressed: _points.isEmpty
                ? null
                : () => setState(() => _points.removeLast()),
            icon: const Icon(Icons.undo_rounded),
          ),
          IconButton(
            tooltip: 'Hapus semua titik',
            onPressed: _points.isEmpty ? null : () => setState(_points.clear),
            icon: const Icon(Icons.delete_sweep_outlined),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: Stack(
              children: [
                FlutterMap(
                  mapController: _mapController,
                  options: MapOptions(
                    initialCenter: _initialCenter,
                    initialZoom: widget.farm.boundaryGeoJson == null ? 6 : 16,
                    onTap: (_, point) {
                      if (!_isTracking) _addPoint(point);
                    },
                  ),
                  children: [
                    TileLayer(
                      urlTemplate:
                          'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                      userAgentPackageName: 'com.example.sawitq',
                    ),
                    if (_points.length >= 2)
                      PolygonLayer(
                        polygons: [
                          Polygon(
                            points: _points,
                            color: SawitQColors.leaf.withValues(alpha: 0.22),
                            borderColor: SawitQColors.forest,
                            borderStrokeWidth: 3,
                          ),
                        ],
                      ),
                    MarkerLayer(
                      markers: [
                        for (var index = 0; index < _points.length; index++)
                          Marker(
                            point: _points[index],
                            width: 34,
                            height: 38,
                            child: Container(
                              alignment: Alignment.topCenter,
                              decoration: const BoxDecoration(
                                color: SawitQColors.orange,
                                shape: BoxShape.circle,
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black26,
                                    blurRadius: 5,
                                  ),
                                ],
                              ),
                              child: Center(
                                child: Text(
                                  '${index + 1}',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                    RichAttributionWidget(
                      attributions: [
                        TextSourceAttribution('© OpenStreetMap contributors'),
                      ],
                    ),
                  ],
                ),
                Positioned(
                  left: 14,
                  right: 14,
                  top: 14,
                  child: Card(
                    color: Colors.white.withValues(alpha: 0.96),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.straighten_rounded,
                            color: SawitQColors.forest,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  measuredPoints
                                      ? '${area.toStringAsFixed(3)} ha'
                                      : '${_points.length} titik batas',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 16,
                                  ),
                                ),
                                Text(
                                  measuredPoints
                                      ? '${(area * 10000).toStringAsFixed(0)} m² • luas perkiraan'
                                      : 'Ketuk peta untuk menandai sudut kebun',
                                  style: const TextStyle(fontSize: 11),
                                ),
                              ],
                            ),
                          ),
                          if (_lastAccuracy != null)
                            Text(
                              'GPS ±${_lastAccuracy!.toStringAsFixed(0)} m',
                              style: const TextStyle(
                                fontSize: 10,
                                color: SawitQColors.forest,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
                if (_error != null)
                  Positioned(
                    left: 14,
                    right: 14,
                    bottom: 14,
                    child: Material(
                      color: Colors.red.shade50,
                      borderRadius: BorderRadius.circular(12),
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Text(
                          _error!,
                          style: TextStyle(
                            color: Colors.red.shade800,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _addCurrentLocation,
                          icon: const Icon(Icons.my_location_rounded),
                          label: const Text('Tambah titik GPS'),
                        ),
                      ),
                      const SizedBox(width: 9),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _toggleTracking,
                          icon: Icon(
                            _isTracking
                                ? Icons.stop_circle_outlined
                                : Icons.directions_walk_rounded,
                          ),
                          label: Text(
                            _isTracking
                                ? 'Hentikan GPS'
                                : 'Ukur sambil berjalan',
                          ),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: _isTracking
                                ? Colors.red.shade700
                                : SawitQColors.forest,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Ketuk peta untuk menggambar batas atau berjalan mengikuti batas dengan GPS. Akurasi bergantung perangkat, sinyal, dan kondisi lapangan; hasil ini estimasi, bukan pengukuran kadaster.',
                    style: TextStyle(
                      fontSize: 10,
                      height: 1.4,
                      color: Colors.black54,
                    ),
                  ),
                  const SizedBox(height: 10),
                  FilledButton.icon(
                    onPressed: _isSaving ? null : _save,
                    icon: _isSaving
                        ? const SizedBox.square(
                            dimension: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.save_outlined),
                    label: Text(
                      _isSaving ? 'Menyimpan...' : 'Simpan lokasi & luas',
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
