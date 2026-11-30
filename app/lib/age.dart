int? ageFromBirth(String bd, [DateTime? today]) {
  if (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(bd)) return null;
  final v = bd.split('-').map(int.parse).toList();
  final d = DateTime(v[0], v[1], v[2]);
  if (d.year != v[0] || d.month != v[1] || d.day != v[2]) return null;
  final n = today ?? DateTime.now();
  var a = n.year - d.year;
  if (n.month < d.month || (n.month == d.month && n.day < d.day)) a--;
  return a < 0 ? null : a;
}
String dAge(String bd) => '${ageFromBirth(bd) ?? '—'}';
