String two(int n) => n.toString().padLeft(2, '0');

String formatoFecha(DateTime d) =>
    '${two(d.day)}/${two(d.month)}/${d.year}  ${two(d.hour)}:${two(d.minute)}';

String formatoDuracion(int seg) {
  final h = seg ~/ 3600;
  final m = (seg % 3600) ~/ 60;
  final s = seg % 60;
  return h > 0 ? '${two(h)}:${two(m)}:${two(s)}' : '${two(m)}:${two(s)}';
}

String formatoKm(double metros) => (metros / 1000).toStringAsFixed(2);
