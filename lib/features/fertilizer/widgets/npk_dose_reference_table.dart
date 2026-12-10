import 'package:flutter/material.dart';

import '../../../theme/sawitq_theme.dart';

/// Shared NPK reference table used by both the guide and calculator pages.
class NpkDoseReferenceTable extends StatelessWidget {
  const NpkDoseReferenceTable({required this.isPeat, super.key});

  final bool isPeat;

  static const _mineralRows = <_NpkDoseRow>[
    _NpkDoseRow('Lubang tanam', ['—', '500', '500', '—']),
    _NpkDoseRow('1 bulan', ['100', '—', '—', '—']),
    _NpkDoseRow('3 bulan', ['—', '750', '200', '—']),
    _NpkDoseRow('5 bulan', ['—', '500', '200', '—']),
    _NpkDoseRow('8 bulan', ['—', '1.250', '200', '—']),
    _NpkDoseRow('12 bulan', ['—', '750', '200', '25']),
    _NpkDoseRow('Jumlah tahun 1', ['100', '3.250', '1.500', '25'], total: true),
    _NpkDoseRow('16 bulan', ['—', '2.000', '500', '—']),
    _NpkDoseRow('20 bulan', ['—', '1.000', '500', '—']),
    _NpkDoseRow('24 bulan', ['—', '2.500', '750', '50']),
    _NpkDoseRow('Jumlah tahun 2', ['—', '5.500', '1.750', '50'], total: true),
    _NpkDoseRow('28 bulan', ['—', '2.500', '750', '—']),
    _NpkDoseRow('32 bulan', ['—', '1.250', '1.000', '—']),
    _NpkDoseRow('36 bulan', ['—', '2.750', '1.000', '75']),
    _NpkDoseRow('Jumlah tahun 3', ['—', '6.500', '2.750', '75'], total: true),
    _NpkDoseRow('TOTAL', ['100', '15.250', '6.000', '150'], total: true),
  ];

  static const _peatRows = <_NpkDoseRow>[
    _NpkDoseRow('Lubang tanam', ['—', '500', '500', '—', '25', '25']),
    _NpkDoseRow('1 bulan', ['100', '—', '—', '—', '—', '—']),
    _NpkDoseRow('3 bulan', ['—', '750', '200', '—', '—', '—']),
    _NpkDoseRow('5 bulan', ['—', '500', '200', '—', '—', '—']),
    _NpkDoseRow('8 bulan', ['—', '1.250', '200', '—', '—', '—']),
    _NpkDoseRow('12 bulan', ['—', '750', '300', '25', '25', '25']),
    _NpkDoseRow('Jumlah tahun 1', [
      '100',
      '3.250',
      '1.500',
      '25',
      '25',
      '50',
    ], total: true),
    _NpkDoseRow('16 bulan', ['—', '2.000', '500', '—', '—', '—']),
    _NpkDoseRow('20 bulan', ['—', '1.000', '500', '—', '30', '30']),
    _NpkDoseRow('24 bulan', ['—', '2.500', '750', '50', '30', '30']),
    _NpkDoseRow('Jumlah tahun 2', [
      '—',
      '5.500',
      '1.750',
      '50',
      '30',
      '30',
    ], total: true),
    _NpkDoseRow('28 bulan', ['—', '2.500', '750', '—', '75', '45']),
    _NpkDoseRow('32 bulan', ['—', '1.250', '1.000', '—', '—', '—']),
    _NpkDoseRow('36 bulan', ['—', '2.750', '1.000', '75', '—', '—']),
    _NpkDoseRow('Jumlah tahun 3', [
      '—',
      '6.500',
      '2.750',
      '75',
      '75',
      '45',
    ], total: true),
    _NpkDoseRow('TOTAL', [
      '100',
      '15.250',
      '6.000',
      '150',
      '125',
      '125',
    ], total: true),
  ];

  @override
  Widget build(BuildContext context) {
    final headers = isPeat
        ? const [
            'Umur tanaman',
            'Urea',
            'NPK\n(12:12:17:2)',
            'Dolomit',
            'Borax',
            'CuEDTA\n(chelated)',
            'ZnEDTA\n(chelated)',
          ]
        : const [
            'Umur tanaman',
            'Urea',
            'NPK\n(12:12:17:2)',
            'Dolomit',
            'Borax',
          ];
    final rows = isPeat ? _peatRows : _mineralRows;

    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          headingRowColor: WidgetStateProperty.all(SawitQColors.forest),
          dataRowMinHeight: 34,
          dataRowMaxHeight: 42,
          headingRowHeight: 50,
          horizontalMargin: 10,
          columnSpacing: 14,
          columns: [
            for (final header in headers)
              DataColumn(
                label: Text(
                  header,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
          ],
          rows: [
            for (var index = 0; index < rows.length; index++)
              DataRow(
                color: WidgetStateProperty.resolveWith((states) {
                  if (rows[index].total) return SawitQColors.paleGreen;
                  return index.isEven ? Colors.white : const Color(0xFFF6F8F5);
                }),
                cells: [
                  DataCell(
                    Text(
                      rows[index].age,
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: rows[index].total
                            ? FontWeight.w800
                            : FontWeight.w500,
                      ),
                    ),
                  ),
                  for (final value in rows[index].values)
                    DataCell(
                      Align(
                        alignment: Alignment.center,
                        child: Text(
                          value,
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: rows[index].total
                                ? FontWeight.w800
                                : FontWeight.w500,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

class _NpkDoseRow {
  const _NpkDoseRow(this.age, this.values, {this.total = false});

  final String age;
  final List<String> values;
  final bool total;
}
