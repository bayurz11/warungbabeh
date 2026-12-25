import 'package:flutter/services.dart';

String formatIndonesianNumber(
  num value, {
  int decimalDigits = 0,
  bool trimTrailingZeros = true,
}) {
  final isNegative = value < 0;
  final absolute = value.abs();
  final fixed = absolute.toStringAsFixed(decimalDigits);
  final parts = fixed.split('.');
  final integerPart = _groupThousands(parts.first);

  String result = integerPart;
  if (decimalDigits > 0 && parts.length > 1) {
    var fraction = parts[1];
    if (trimTrailingZeros) {
      fraction = fraction.replaceFirst(RegExp(r'0+$'), '');
    }
    if (fraction.isNotEmpty) {
      result = '$result,$fraction';
    }
  }

  return isNegative ? '-$result' : result;
}

String formatRupiah(num value, {bool withPrefix = true}) {
  final formatted = formatIndonesianNumber(
    value,
    decimalDigits: 0,
    trimTrailingZeros: true,
  );
  return withPrefix ? 'Rp $formatted' : formatted;
}

double parseIndonesianNumber(String? raw) {
  if (raw == null || raw.trim().isEmpty) {
    return 0;
  }

  final normalized = raw
      .replaceAll('.', '')
      .replaceAll(',', '.')
      .replaceAll(RegExp(r'[^0-9\.-]'), '');

  return double.tryParse(normalized) ?? 0;
}

class IndonesianNumberInputFormatter extends TextInputFormatter {
  IndonesianNumberInputFormatter({
    this.allowDecimal = false,
    this.decimalDigits = 2,
  });

  final bool allowDecimal;
  final int decimalDigits;

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final raw = newValue.text;
    if (raw.isEmpty) {
      return const TextEditingValue();
    }

    final sanitized = _sanitize(raw);
    final formatted = _formatSanitized(sanitized);

    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }

  String _sanitize(String raw) {
    final buffer = StringBuffer();
    var hasDecimalSeparator = false;
    var writtenDecimals = 0;

    for (final rune in raw.runes) {
      final char = String.fromCharCode(rune);
      final isDigit = char.codeUnitAt(0) >= 48 && char.codeUnitAt(0) <= 57;

      if (isDigit) {
        if (allowDecimal && hasDecimalSeparator) {
          if (writtenDecimals >= decimalDigits) {
            continue;
          }
          writtenDecimals++;
        }
        buffer.write(char);
        continue;
      }

      if (allowDecimal && (char == ',' || char == '.')) {
        if (hasDecimalSeparator) {
          continue;
        }
        hasDecimalSeparator = true;
        buffer.write(',');
      }
    }

    return buffer.toString();
  }

  String _formatSanitized(String sanitized) {
    if (sanitized.isEmpty) {
      return '';
    }

    final parts = sanitized.split(',');
    final integerRaw = parts.first.replaceFirst(RegExp(r'^0+(?=\d)'), '');
    final integerPart = _groupThousands(integerRaw.isEmpty ? '0' : integerRaw);

    if (!allowDecimal || parts.length == 1) {
      return integerPart;
    }

    return '$integerPart,${parts[1]}';
  }
}

String _groupThousands(String raw) {
  if (raw.isEmpty) {
    return '0';
  }

  final buffer = StringBuffer();
  for (var i = 0; i < raw.length; i++) {
    final reverseIndex = raw.length - i;
    buffer.write(raw[i]);
    if (reverseIndex > 1 && reverseIndex % 3 == 1) {
      buffer.write('.');
    }
  }
  return buffer.toString();
}
