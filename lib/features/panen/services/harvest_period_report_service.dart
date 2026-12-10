import 'package:esc_pos_utils_plus/esc_pos_utils_plus.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../models/farm_harvest_record.dart';

class HarvestPeriodReportService {
  const HarvestPeriodReportService._();

  static List<FarmHarvestRecord> weighedRecords(
    List<FarmHarvestRecord> records,
  ) => records.where((record) => record.weightKg != null).toList();

  static double totalWeightKg(List<FarmHarvestRecord> records) =>
      weighedRecords(
        records,
      ).fold<double>(0, (total, record) => total + record.weightKg!);

  static List<FarmHarvestRecord> completeWeighRecords(
    List<FarmHarvestRecord> records,
  ) => records.where((record) => record.averageBunchWeightKg != null).toList();

  static int totalBunches(List<FarmHarvestRecord> records) =>
      completeWeighRecords(
        records,
      ).fold<int>(0, (total, record) => total + record.bunchCount!);

  static double? averageBunchWeightKg(List<FarmHarvestRecord> records) {
    final complete = completeWeighRecords(records);
    final bunches = totalBunches(records);
    if (complete.isEmpty || bunches == 0) return null;
    final weight = complete.fold<double>(
      0,
      (total, record) => total + record.weightKg!,
    );
    return weight / bunches;
  }

  static String fileName(String periodLabel) {
    final safeLabel = periodLabel
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
        .replaceAll(RegExp(r'^-+|-+$'), '');
    return 'laporan-timbang-${safeLabel.isEmpty ? 'panen' : safeLabel}.pdf';
  }

  static Future<List<int>> buildPdf({
    required String periodLabel,
    required List<FarmHarvestRecord> records,
    required Map<String, String> farmNames,
  }) async {
    final weighed = weighedRecords(records);
    final totalKg = totalWeightKg(records);
    final totalBunchCount = totalBunches(records);
    final averageBjr = averageBunchWeightKg(records);
    final document = pw.Document();
    document.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        build: (context) => [
          pw.Text(
            'LAPORAN TIMBANG PRODUKSI',
            style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 4),
          pw.Text('Periode: $periodLabel'),
          pw.SizedBox(height: 14),
          pw.Container(
            padding: const pw.EdgeInsets.all(12),
            decoration: pw.BoxDecoration(
              color: PdfColors.green50,
              borderRadius: pw.BorderRadius.circular(6),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text('Total hasil timbang'),
                pw.Text(
                  '${_number(totalKg, 1)} kg',
                  style: pw.TextStyle(
                    fontSize: 16,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 6),
          pw.Text(
            'Jumlah tandan terhitung: ${_number(totalBunchCount, 0)}  |  BJR: ${averageBjr == null ? '-' : '${_number(averageBjr, 2)} kg/tandan'}',
            style: const pw.TextStyle(fontSize: 10),
          ),
          pw.SizedBox(height: 4),
          pw.Text(
            '${weighed.length} catatan timbang${records.length == weighed.length ? '' : ' - ${records.length - weighed.length} catatan tanpa berat tidak disertakan'}',
            style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700),
          ),
          pw.SizedBox(height: 18),
          if (weighed.isEmpty)
            pw.Text('Tidak ada catatan timbang pada periode ini.')
          else
            pw.Table(
              border: pw.TableBorder.all(color: PdfColors.grey400, width: 0.5),
              columnWidths: const {
                0: pw.FlexColumnWidth(0.7),
                1: pw.FlexColumnWidth(2.2),
                2: pw.FlexColumnWidth(1.7),
                3: pw.FlexColumnWidth(1.1),
                4: pw.FlexColumnWidth(1.2),
                5: pw.FlexColumnWidth(1.1),
                6: pw.FlexColumnWidth(1.1),
              },
              children: [
                _tableRow([
                  'No.',
                  'Kebun / TPH',
                  'Tanggal periode',
                  'Metode',
                  'Tandan',
                  'Berat (kg)',
                  'BJR (kg/tandan)',
                ], header: true),
                for (var index = 0; index < weighed.length; index++)
                  _tableRow([
                    '${index + 1}',
                    '${farmNames[weighed[index].farmId] ?? 'Kebun'}${weighed[index].tphName == null ? '' : '\nTPH ${weighed[index].tphName}'}',
                    '${_date(weighed[index].periodStartDate)} - ${_date(weighed[index].periodEndDate)}',
                    weighed[index].method.label,
                    weighed[index].bunchCount == null
                        ? '-'
                        : _number(weighed[index].bunchCount!, 0),
                    _number(weighed[index].weightKg!, 1),
                    weighed[index].averageBunchWeightKg == null
                        ? '-'
                        : _number(weighed[index].averageBunchWeightKg!, 2),
                  ]),
              ],
            ),
          pw.SizedBox(height: 24),
          pw.Divider(color: PdfColors.grey400),
          pw.Text(
            'Dicetak dari SawitQ - ${_date(DateTime.now())}',
            style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700),
          ),
        ],
      ),
    );
    return document.save();
  }

  static Future<List<int>> buildThermalReceipt({
    required String periodLabel,
    required List<FarmHarvestRecord> records,
    required Map<String, String> farmNames,
    required int paperWidthMm,
    required int feedLines,
    required bool cutPaper,
  }) async {
    final weighed = weighedRecords(records);
    final totalBunchCount = totalBunches(records);
    final averageBjr = averageBunchWeightKg(records);
    final paperSize = paperWidthMm == 58 ? PaperSize.mm58 : PaperSize.mm80;
    final profile = await CapabilityProfile.load();
    final generator = Generator(paperSize, profile);
    final bytes = <int>[];
    bytes.addAll(
      generator.text(
        'LAPORAN TIMBANG PRODUKSI',
        styles: const PosStyles(
          align: PosAlign.center,
          bold: true,
          height: PosTextSize.size2,
          width: PosTextSize.size2,
        ),
        linesAfter: 1,
      ),
    );
    bytes.addAll(generator.text('Periode: $periodLabel'));
    bytes.addAll(generator.text('Dicetak: ${_date(DateTime.now())}'));
    bytes.addAll(generator.hr());
    bytes.addAll(
      generator.text(
        'TOTAL: ${_number(totalWeightKg(records), 1)} kg',
        styles: const PosStyles(bold: true, height: PosTextSize.size2),
        linesAfter: 1,
      ),
    );
    bytes.addAll(generator.text('Catatan timbang: ${weighed.length}'));
    bytes.addAll(
      generator.text(
        'TANDAN: ${_number(totalBunchCount, 0)}  BJR: ${averageBjr == null ? '-' : '${_number(averageBjr, 2)} kg/tandan'}',
        styles: const PosStyles(bold: true),
      ),
    );
    if (records.length > weighed.length) {
      bytes.addAll(
        generator.text(
          'Catatan tanpa berat tidak disertakan: ${records.length - weighed.length}',
        ),
      );
    }
    bytes.addAll(generator.hr());
    if (weighed.isEmpty) {
      bytes.addAll(generator.text('Tidak ada hasil timbang pada periode ini.'));
    }
    for (var index = 0; index < weighed.length; index++) {
      final record = weighed[index];
      final farmName = farmNames[record.farmId] ?? 'Kebun';
      bytes.addAll(
        generator.text(
          '${index + 1}. $farmName${record.tphName == null ? '' : ' / TPH ${record.tphName}'}',
          styles: const PosStyles(bold: true),
        ),
      );
      bytes.addAll(
        generator.text(
          '${_date(record.periodStartDate)}-${_date(record.periodEndDate)} - ${record.method.label}',
        ),
      );
      bytes.addAll(
        generator.text(
          '${_number(record.weightKg!, 1)} kg',
          styles: const PosStyles(align: PosAlign.right, bold: true),
        ),
      );
      if (record.averageBunchWeightKg != null) {
        bytes.addAll(
          generator.text(
            '${_number(record.bunchCount!, 0)} tandan  |  BJR ${_number(record.averageBunchWeightKg!, 2)} kg/tandan',
          ),
        );
      }
      bytes.addAll(generator.hr(ch: '-'));
    }
    bytes.addAll(
      generator.text(
        'SawitQ',
        styles: const PosStyles(align: PosAlign.center),
        linesAfter: 1,
      ),
    );
    bytes.addAll(generator.feed(feedLines.clamp(0, 8)));
    if (cutPaper) bytes.addAll(generator.cut());
    return bytes;
  }

  static pw.TableRow _tableRow(
    List<String> cells, {
    bool header = false,
  }) => pw.TableRow(
    decoration: header
        ? const pw.BoxDecoration(color: PdfColors.green100)
        : null,
    children: [
      for (final cell in cells)
        pw.Padding(
          padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 7),
          child: pw.Text(
            cell,
            style: pw.TextStyle(
              fontSize: header ? 9 : 8,
              fontWeight: header ? pw.FontWeight.bold : pw.FontWeight.normal,
            ),
          ),
        ),
    ],
  );

  static String _date(DateTime value) =>
      '${value.day.toString().padLeft(2, '0')}/${value.month.toString().padLeft(2, '0')}/${value.year}';

  static String _number(num value, int decimals) {
    final fixed = value.toStringAsFixed(decimals).split('.');
    final integer = fixed.first.replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (_) => '.',
    );
    return decimals == 0 ? integer : '$integer,${fixed.last}';
  }
}
