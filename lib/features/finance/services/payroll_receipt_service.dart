import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../shared/utils/number_format.dart';
import '../models/finance_records.dart';

class PayrollReceiptService {
  const PayrollReceiptService._();

  static String fileName(PayrollReceipt receipt) {
    final safeName = receipt.memberName
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
        .replaceAll(RegExp(r'^-+|-+$'), '');
    return 'nota-gajian-${safeName.isEmpty ? 'anggota' : safeName}.pdf';
  }

  static Future<List<int>> buildPdf({
    required String organizationName,
    required PayrollReceipt receipt,
    required List<FinanceDeduction> deductions,
  }) async {
    final document = pw.Document();
    document.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a5,
        margin: const pw.EdgeInsets.all(28),
        build: (context) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Center(
              child: pw.Text(
                'NOTA GAJIAN',
                style: pw.TextStyle(
                  fontSize: 20,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
            ),
            pw.SizedBox(height: 4),
            pw.Center(child: pw.Text(organizationName)),
            pw.SizedBox(height: 18),
            _line('Nama anggota', receipt.memberName),
            _line('Nomor kebun', receipt.farmNumber),
            _line(
              'Periode',
              '${_date(receipt.periodStart)} - ${_date(receipt.periodEnd)}',
            ),
            pw.Divider(),
            _amountLine('Gaji kotor', receipt.grossSalary),
            if (deductions.isEmpty && receipt.deductionTotal == 0)
              _amountLine('Potongan', 0)
            else ...[
              pw.Padding(
                padding: const pw.EdgeInsets.only(top: 8, bottom: 4),
                child: pw.Text(
                  'Potongan',
                  style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
                ),
              ),
              for (final deduction in deductions)
                _amountLine(deduction.title, deduction.amount, indent: true),
              _amountLine('Total potongan', receipt.deductionTotal),
            ],
            _amountLine('Simpanan anggota', receipt.savingsContribution),
            _amountLine('Angsuran pinjaman', receipt.loanRepayment),
            pw.Divider(thickness: 1.5),
            pw.Container(
              padding: const pw.EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 10,
              ),
              decoration: const pw.BoxDecoration(color: PdfColors.green50),
              child: _amountLine(
                'GAJI BERSIH DITERIMA',
                receipt.netSalary,
                bold: true,
              ),
            ),
            pw.Spacer(),
            pw.Divider(),
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [_signature('Penerima'), _signature('Pengurus')],
            ),
            pw.SizedBox(height: 8),
            pw.Center(
              child: pw.Text(
                'Dicetak dari SawitQ pada ${_date(DateTime.now())}',
                style: const pw.TextStyle(
                  fontSize: 8,
                  color: PdfColors.grey700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
    return document.save();
  }

  static pw.Widget _line(String label, String value) => pw.Padding(
    padding: const pw.EdgeInsets.symmetric(vertical: 3),
    child: pw.Row(
      children: [
        pw.SizedBox(width: 92, child: pw.Text(label)),
        pw.Text(':  $value'),
      ],
    ),
  );

  static pw.Widget _amountLine(
    String label,
    num amount, {
    bool bold = false,
    bool indent = false,
  }) => pw.Padding(
    padding: pw.EdgeInsets.only(left: indent ? 12 : 0, top: 4, bottom: 4),
    child: pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
      children: [
        pw.Expanded(
          child: pw.Text(
            label,
            style: pw.TextStyle(
              fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
              fontSize: bold ? 12 : 10,
            ),
          ),
        ),
        pw.Text(
          'Rp ${formatThousands(amount, decimals: 0)}',
          style: pw.TextStyle(
            fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
            fontSize: bold ? 12 : 10,
          ),
        ),
      ],
    ),
  );

  static pw.Widget _signature(String label) => pw.Column(
    children: [
      pw.SizedBox(height: 38),
      pw.Container(width: 120, child: pw.Divider()),
      pw.Text(label, style: const pw.TextStyle(fontSize: 9)),
    ],
  );

  static String _date(DateTime date) =>
      '${date.day.toString().padLeft(2, '0')}/'
      '${date.month.toString().padLeft(2, '0')}/${date.year}';
}
