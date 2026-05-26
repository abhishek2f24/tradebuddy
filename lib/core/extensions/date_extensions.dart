import 'package:intl/intl.dart';

extension DateTimeX on DateTime {
  String get displayDate => DateFormat('dd MMM yyyy').format(this);
  String get displayTime => DateFormat('hh:mm a').format(this);
  String get displayDateTime => DateFormat('dd MMM, hh:mm a').format(this);
  String get monthKey => DateFormat('yyyy-MM').format(this);

  bool isSameDay(DateTime other) =>
      year == other.year && month == other.month && day == other.day;
}
