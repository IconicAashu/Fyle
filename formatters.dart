class FyleFormatters {
  const FyleFormatters._();

  static const List<String> _units = ['B', 'KB', 'MB', 'GB', 'TB'];

  static String formatBytes(int bytes, {int decimals = 1}) {
    if (bytes <= 0) return '0 B';
    var value = bytes.toDouble();
    var unitIdx = 0;
    while (value >= 1000 && unitIdx < _units.length - 1) {
      value /= 1000;
      unitIdx++;
    }
    if (unitIdx == 0) {
      return '${bytes.toString()} B';
    }
    final fixed = value >= 100 ? value.toStringAsFixed(0) : value.toStringAsFixed(decimals);
    return '$fixed ${_units[unitIdx]}';
  }

  static String formatRelativeDate(DateTime date, {DateTime? now}) {
    final ref = now ?? DateTime.now();
    final diff = ref.difference(date);
    if (diff.inSeconds < 60 && !diff.isNegative) return 'Just now';
    if (diff.inMinutes < 60 && !diff.isNegative) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24 && date.day == ref.day && date.month == ref.month) {
      return '${diff.inHours}h ago';
    }
    final yesterday = ref.subtract(const Duration(days: 1));
    if (date.year == yesterday.year &&
        date.month == yesterday.month &&
        date.day == yesterday.day) {
      return 'Yesterday';
    }
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    final m = months[(date.month - 1).clamp(0, 11)];
    if (date.year == ref.year) {
      return '$m ${date.day}';
    }
    return '$m ${date.day}, ${date.year}';
  }

  static String formatFullDateTime(DateTime date) {
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    final m = months[(date.month - 1).clamp(0, 11)];
    final h = date.hour % 12 == 0 ? 12 : date.hour % 12;
    final min = date.minute.toString().padLeft(2, '0');
    final period = date.hour >= 12 ? 'PM' : 'AM';
    return '$m ${date.day}, ${date.year} · $h:$min $period';
  }

  static String formatCount(int count, String singular, {String? plural}) {
    if (count == 1) return '1 $singular';
    return '$count ${plural ?? '${singular}s'}';
  }
}
