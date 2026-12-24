import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';

String formatZoneCurrency(
  BuildContext context, {
  required double amount,
  required String currencyCode,
  required String currencySymbol,
}) {
  return NumberFormat.currency(
    locale: Localizations.localeOf(context).toLanguageTag(),
    name: currencyCode,
    symbol: currencySymbol,
    decimalDigits: currencyCode == 'UGX' ? 0 : 2,
  ).format(amount);
}
