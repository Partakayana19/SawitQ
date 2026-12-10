import 'package:flutter/material.dart';

import '../../../theme/sawitq_theme.dart';
import '../../farms/models/palm_farm.dart';
import '../data/bmkg_weather_service.dart';

class BmkgFarmWeatherSheet extends StatefulWidget {
  const BmkgFarmWeatherSheet({required this.farm, super.key});

  final PalmFarm farm;

  @override
  State<BmkgFarmWeatherSheet> createState() => _BmkgFarmWeatherSheetState();
}

class _BmkgFarmWeatherSheetState extends State<BmkgFarmWeatherSheet> {
  late final BmkgWeatherService _service;
  late Future<BmkgWeatherForecast> _forecast;

  @override
  void initState() {
    super.initState();
    _service = BmkgWeatherService();
    _forecast = _load();
  }

  @override
  void dispose() {
    _service.close();
    super.dispose();
  }

  Future<BmkgWeatherForecast> _load() =>
      _service.fetchForecast(widget.farm.bmkgAdm4Code!);

  void _retry() => setState(() => _forecast = _load());

  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    child: Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * .9,
      ),
      decoration: const BoxDecoration(
        color: SawitQColors.canvas,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: Column(
        children: [
          const SizedBox(height: 10),
          Container(
            width: 42,
            height: 4,
            decoration: BoxDecoration(
              color: SawitQColors.border,
              borderRadius: BorderRadius.circular(4),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 17, 12, 12),
            child: Row(
              children: [
                const CircleAvatar(
                  backgroundColor: SawitQColors.paleGreen,
                  child: Icon(Icons.cloud_outlined, color: SawitQColors.forest),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Prakiraan cuaca kebun',
                        style: TextStyle(
                          color: SawitQColors.text,
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        widget.farm.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: SawitQColors.mutedText,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Perbarui prakiraan',
                  onPressed: _retry,
                  icon: const Icon(Icons.refresh_rounded),
                ),
                IconButton(
                  tooltip: 'Tutup',
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
          ),
          Flexible(
            child: FutureBuilder<BmkgWeatherForecast>(
              future: _forecast,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(
                    child: Padding(
                      padding: EdgeInsets.all(36),
                      child: CircularProgressIndicator(),
                    ),
                  );
                }
                if (snapshot.hasError || !snapshot.hasData) {
                  final message = snapshot.error is BmkgWeatherException
                      ? (snapshot.error! as BmkgWeatherException).message
                      : 'Koneksi atau format data BMKG sedang tidak tersedia.';
                  return _WeatherError(message: message, onRetry: _retry);
                }
                return _WeatherForecastContent(forecast: snapshot.data!);
              },
            ),
          ),
        ],
      ),
    ),
  );
}

class _WeatherForecastContent extends StatelessWidget {
  const _WeatherForecastContent({required this.forecast});

  final BmkgWeatherForecast forecast;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final upcoming = forecast.points
        .where((point) => point.localDateTime.isAfter(now))
        .toList();
    final next24Hours = upcoming
        .where(
          (point) =>
              point.localDateTime.isBefore(now.add(const Duration(hours: 24))),
        )
        .toList();
    final rain24Hours = next24Hours.fold<double>(
      0,
      (total, point) => total + (point.rainfallMm ?? 0),
    );
    final pointsByDay = <DateTime, List<BmkgForecastPoint>>{};
    for (final point in upcoming) {
      final date = point.localDateTime;
      final day = DateTime(date.year, date.month, date.day);
      pointsByDay.putIfAbsent(day, () => []).add(point);
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 0, 18, 22),
      children: [
        _LocationSummary(location: forecast.location),
        const SizedBox(height: 14),
        _FarmWorkAdvice(rainfallNext24Hours: rain24Hours),
        const SizedBox(height: 19),
        Row(
          children: [
            const Expanded(
              child: Text(
                'Prakiraan 3 hari',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
              ),
            ),
            Text(
              '${forecast.points.length} waktu',
              style: const TextStyle(
                color: SawitQColors.mutedText,
                fontSize: 11,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        if (pointsByDay.isEmpty)
          const Text('Tidak ada prakiraan mendatang yang tersedia.')
        else
          for (final entry in pointsByDay.entries) ...[
            Padding(
              padding: const EdgeInsets.only(top: 10, bottom: 8),
              child: Text(
                _dateLabel(entry.key),
                style: const TextStyle(
                  color: SawitQColors.forest,
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            SizedBox(
              height: 148,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: entry.value.length,
                separatorBuilder: (_, _) => const SizedBox(width: 9),
                itemBuilder: (context, index) =>
                    _ForecastPointCard(point: entry.value[index]),
              ),
            ),
          ],
        const SizedBox(height: 17),
        const Divider(),
        const SizedBox(height: 6),
        if (forecast.analysisDate != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 5),
            child: Text(
              'Pembaruan data BMKG: ${_dateTimeLabel(forecast.analysisDate!)}',
              style: const TextStyle(
                color: SawitQColors.mutedText,
                fontSize: 10,
              ),
            ),
          ),
        Text(
          'Sumber prakiraan: BMKG — data terbuka prakiraan cuaca desa/kelurahan. '
          'Pembaruan dan kondisi aktual dapat berubah; sesuaikan pekerjaan dengan kondisi kebun dan label produk.',
          style: TextStyle(
            color: Colors.blueGrey.shade700,
            fontSize: 10,
            height: 1.45,
          ),
        ),
      ],
    );
  }
}

class _LocationSummary extends StatelessWidget {
  const _LocationSummary({required this.location});

  final BmkgWeatherLocation location;

  @override
  Widget build(BuildContext context) {
    final parts = [
      location.village,
      location.district,
      location.city,
      location.province,
    ].where((part) => part.trim().isNotEmpty).toSet().toList();
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: SawitQColors.border),
      ),
      child: Row(
        children: [
          const Icon(Icons.location_on_outlined, color: SawitQColors.forest),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              parts.isEmpty ? 'Lokasi prakiraan BMKG' : parts.join(', '),
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}

class _FarmWorkAdvice extends StatelessWidget {
  const _FarmWorkAdvice({required this.rainfallNext24Hours});

  final double rainfallNext24Hours;

  @override
  Widget build(BuildContext context) {
    final rainy = rainfallNext24Hours >= 5;
    final heavy = rainfallNext24Hours >= 20;
    final color = rainy ? SawitQColors.orangeDark : SawitQColors.forest;
    final background = rainy ? SawitQColors.orangeSoft : SawitQColors.paleGreen;
    final title = heavy
        ? 'Potensi hujan cukup tinggi'
        : rainy
        ? 'Perhatikan jadwal aplikasi'
        : 'Cuaca relatif mendukung';
    final advice = rainy
        ? 'Prakiraan hujan sekitar ${rainfallNext24Hours.toStringAsFixed(1)} mm dalam 24 jam. Pertimbangkan menunda penyemprotan atau pemupukan daun bila hujan berdekatan dengan waktu aplikasi; ikuti petunjuk label produk.'
        : 'Prakiraan hujan sekitar ${rainfallNext24Hours.toStringAsFixed(1)} mm dalam 24 jam. Tetap periksa kondisi lapangan dan kebutuhan air tanaman sebelum bekerja.';
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            rainy ? Icons.umbrella_outlined : Icons.eco_outlined,
            color: color,
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: color,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  advice,
                  style: TextStyle(color: color, fontSize: 10, height: 1.45),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ForecastPointCard extends StatelessWidget {
  const _ForecastPointCard({required this.point});

  final BmkgForecastPoint point;

  @override
  Widget build(BuildContext context) => Container(
    width: 116,
    padding: const EdgeInsets.all(11),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: SawitQColors.border),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '${point.localDateTime.hour.toString().padLeft(2, '0')}.00',
          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 6),
        if (point.iconUrl != null)
          Image.network(
            point.iconUrl!,
            width: 28,
            height: 28,
            errorBuilder: (_, _, _) => const Icon(
              Icons.cloud_outlined,
              color: SawitQColors.forest,
              size: 25,
            ),
          )
        else
          const Icon(
            Icons.cloud_outlined,
            color: SawitQColors.forest,
            size: 25,
          ),
        const SizedBox(height: 3),
        Text(
          point.description,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600),
        ),
        const Spacer(),
        Text(
          '${point.temperatureCelsius?.toString() ?? '–'}°C  ·  ${point.rainfallMm?.toStringAsFixed(1) ?? '–'} mm',
          maxLines: 1,
          style: const TextStyle(
            color: SawitQColors.mutedText,
            fontSize: 9,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    ),
  );
}

class _WeatherError extends StatelessWidget {
  const _WeatherError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.cloud_off_outlined,
            size: 36,
            color: SawitQColors.mutedText,
          ),
          const SizedBox(height: 10),
          Text(message, textAlign: TextAlign.center),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('Coba lagi'),
          ),
        ],
      ),
    ),
  );
}

String _dateLabel(DateTime date) {
  const days = ['Senin', 'Selasa', 'Rabu', 'Kamis', 'Jumat', 'Sabtu', 'Minggu'];
  const months = [
    'Januari',
    'Februari',
    'Maret',
    'April',
    'Mei',
    'Juni',
    'Juli',
    'Agustus',
    'September',
    'Oktober',
    'November',
    'Desember',
  ];
  return '${days[date.weekday - 1]}, ${date.day} ${months[date.month - 1]}';
}

String _dateTimeLabel(DateTime date) =>
    '${date.day.toString().padLeft(2, '0')}/'
    '${date.month.toString().padLeft(2, '0')}/${date.year} '
    '${date.hour.toString().padLeft(2, '0')}.'
    '${date.minute.toString().padLeft(2, '0')}';
