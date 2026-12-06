import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';

/// Locale-aware grouping: 12,500 (en) / 12 500 (fr).
extension AmountFormatX on BuildContext {
  String amount(int value) => NumberFormat.decimalPattern(
    Localizations.localeOf(this).toLanguageTag(),
  ).format(value);

  /// "+250" / "−300" with grouping.
  String signedAmount(int value) =>
      '${value < 0 ? '−' : '+'}${amount(value.abs())}';
}
