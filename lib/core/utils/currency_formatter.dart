import 'package:intl/intl.dart';

class CurrencyFormatter {
  CurrencyFormatter._();

  static final NumberFormat _guaraniWholeFormatter =
      NumberFormat.decimalPattern('es_PY');
  static final NumberFormat _guaraniDecimalFormatter =
      NumberFormat.decimalPattern('es_PY')
        ..minimumFractionDigits = 2
        ..maximumFractionDigits = 2;

  static String formatGuarani(num amount) {
    final hasFraction = amount != amount.truncateToDouble();
    final formatter = hasFraction
        ? _guaraniDecimalFormatter
        : _guaraniWholeFormatter;
    return '₲ ${formatter.format(amount)}';
  }
}
