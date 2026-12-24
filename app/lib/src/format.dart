/// Shown wherever the API returns null: not measured, which is not zero.
const missing = '–';

String formatNumber(num? value, {int digits = 0}) {
  if (value == null) return missing;
  final parts = value.toStringAsFixed(digits).split('.');
  final whole = parts[0].replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+$)'), (m) => '${m[1]},');
  return parts.length == 1 ? whole : '$whole.${parts[1]}';
}

/// Prices keep extra digits when they are fractions of a cent.
String formatPrice(num? value) {
  if (value == null) return missing;
  if (value == 0) return r'$0';
  if (value.abs() >= 0.01) return '\$${formatNumber(value, digits: 2)}';
  return '\$${value.toStringAsPrecision(2)}';
}

String formatSpeed(num? value) => value == null ? missing : '${formatNumber(value)} t/s';

String formatSeconds(num? value) {
  if (value == null) return missing;
  if (value >= 120) return '${formatNumber(value / 60, digits: 1)} min';
  return '${formatNumber(value, digits: value < 10 ? 2 : 1)} s';
}

String formatPercent(num? fraction, {int digits = 1}) =>
    fraction == null ? missing : '${(fraction * 100).toStringAsFixed(digits)}%';

/// 1,000,000 becomes 1M, 128,000 becomes 128k.
String formatCompact(num? value) {
  if (value == null) return missing;
  for (final (size, unit) in [(1e9, 'B'), (1e6, 'M'), (1e3, 'k')]) {
    if (value >= size) {
      final scaled = (value / size).toStringAsFixed(1);
      return '${scaled.endsWith('.0') ? scaled.substring(0, scaled.length - 2) : scaled}$unit';
    }
  }
  return formatNumber(value);
}

const _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

String formatDate(DateTime? date) =>
    date == null ? missing : '${date.day} ${_months[date.month - 1]} ${date.year}';

String formatMonth(DateTime date) => _months[date.month - 1];

String formatAge(DateTime then, DateTime now) {
  final age = now.difference(then);
  if (age.inMinutes < 1) return 'just now';
  if (age.inHours < 1) return '${age.inMinutes} min ago';
  if (age.inDays < 1) return '${age.inHours} h ago';
  return '${age.inDays} d ago';
}
