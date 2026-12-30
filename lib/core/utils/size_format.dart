/// Formats a size in MB the way the mockups do: "697 MB", "1.2 GB", "6 GB".
String formatMb(int mb) {
  if (mb < 1024) return '$mb MB';
  final gb = mb / 1024;
  final rounded = (gb * 10).round() / 10;
  return rounded == rounded.roundToDouble()
      ? '${rounded.toInt()} GB'
      : '${rounded.toStringAsFixed(1)} GB';
}
