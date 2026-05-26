import 'package:intl/intl.dart';

final _inr = NumberFormat.currency(locale: 'en_IN', symbol: '₹', decimalDigits: 2);

String formatInr(double amount) => _inr.format(amount);

String formatPnl(double amount) {
  final formatted = _inr.format(amount.abs());
  return amount >= 0 ? '+$formatted' : '-$formatted';
}
