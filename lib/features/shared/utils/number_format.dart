import 'package:flutter/services.dart';

String formatThousands(num value, {int decimals = 0}) {
  final fixed = value.toStringAsFixed(decimals);
  final parts = fixed.split('.');
  final grouped = parts.first.replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+(?!\d))'),
    (_) => '.',
  );
  return parts.length == 1 ? grouped : '$grouped,${parts.last}';
}

double? parseGroupedNumber(String value) {
  final normalized = value.trim().replaceAll('.', '').replaceAll(',', '.');
  return double.tryParse(normalized);
}

int? parseGroupedInt(String value) =>
    int.tryParse(value.trim().replaceAll('.', '').replaceAll(',', ''));

class ThousandsInputFormatter extends TextInputFormatter {
  const ThousandsInputFormatter({this.allowDecimal = false});

  final bool allowDecimal;

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final input = newValue.text;
    final decimalIndex = allowDecimal ? input.indexOf(',') : -1;
    final integerInput = decimalIndex < 0
        ? input
        : input.substring(0, decimalIndex);
    final integerDigits = integerInput.replaceAll(RegExp(r'\D'), '');
    final decimalDigits = decimalIndex < 0
        ? ''
        : input.substring(decimalIndex + 1).replaceAll(RegExp(r'\D'), '');
    final grouped = integerDigits.replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (_) => '.',
    );
    final hasDecimal = decimalIndex >= 0;
    final formatted = allowDecimal && hasDecimal
        ? '$grouped,$decimalDigits'
        : grouped;
    final selectionOffset = formatted.length;
    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: selectionOffset),
      composing: TextRange.empty,
    );
  }
}
