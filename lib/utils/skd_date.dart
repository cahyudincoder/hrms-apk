DateTime skdDatePickerInitialDate(
  DateTime candidate, {
  required DateTime firstDate,
  required DateTime lastDate,
}) {
  var date = candidate;
  if (date.isBefore(firstDate)) date = firstDate;
  if (date.isAfter(lastDate)) date = lastDate;
  if (date.weekday != DateTime.sunday) return date;

  final previousDay = date.subtract(const Duration(days: 1));
  if (!previousDay.isBefore(firstDate)) return previousDay;
  final nextDay = date.add(const Duration(days: 1));
  if (!nextDay.isAfter(lastDate)) return nextDay;
  throw StateError('Tidak ada tanggal SKD yang dapat dipilih.');
}
