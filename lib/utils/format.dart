/// Formats an amount in pesos with thousands separators, e.g. 1248 -> ₱1,248.
String peso(double value) {
  final isWhole = value == value.roundToDouble();
  final parts = value.toStringAsFixed(isWhole ? 0 : 2).split('.');
  final whole = parts[0].replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+(?!\d))'),
    (_) => ',',
  );
  return '\u20B1$whole${parts.length > 1 ? '.${parts[1]}' : ''}';
}

/// Formats a date as e.g. "Nov 28, 2026".
String shortDate(DateTime d) {
  const months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
  ];
  return '${months[d.month - 1]} ${d.day}, ${d.year}';
}

/// Formats a date and time as e.g. "Nov 28, 2026, 2:30 PM".
String shortDateTime(DateTime d) {
  final hour = d.hour % 12 == 0 ? 12 : d.hour % 12;
  final minute = d.minute.toString().padLeft(2, '0');
  final period = d.hour >= 12 ? 'PM' : 'AM';
  return '${shortDate(d)}, $hour:$minute $period';
}