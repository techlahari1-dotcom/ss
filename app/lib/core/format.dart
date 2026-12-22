const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
const weekdayNames = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

/// 1234567 -> ₹12,34,567 (Indian grouping)
String inr(num n) {
  final neg = n < 0;
  var s = n.abs().round().toString();
  if (s.length > 3) {
    final last3 = s.substring(s.length - 3);
    var rest = s.substring(0, s.length - 3);
    final parts = <String>[];
    while (rest.length > 2) {
      parts.insert(0, rest.substring(rest.length - 2));
      rest = rest.substring(0, rest.length - 2);
    }
    if (rest.isNotEmpty) parts.insert(0, rest);
    s = '${parts.join(',')},$last3';
  }
  return '${neg ? '-' : ''}₹$s';
}

String initials(String name) {
  final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
  if (parts.isEmpty) return '?';
  if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
  return (parts.first[0] + parts.last[0]).toUpperCase();
}

/// '2026-12-22' -> '22 Dec'
String niceDate(String iso) {
  final p = iso.split('-');
  if (p.length != 3) return iso;
  final m = int.tryParse(p[1]) ?? 0;
  if (m < 1 || m > 12) return iso;
  return '${int.tryParse(p[2]) ?? p[2]} ${_months[m - 1]}';
}

/// '2026-12' -> 'Dec'
String monthShort(String ym) {
  final p = ym.split('-');
  final m = p.length == 2 ? int.tryParse(p[1]) ?? 0 : 0;
  return m >= 1 && m <= 12 ? _months[m - 1] : ym;
}

String isoDate(DateTime d) => '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
String todayIso() => isoDate(DateTime.now());
String todayWeekday() => weekdayNames[DateTime.now().weekday - 1];

String greeting([DateTime? now]) {
  final h = (now ?? DateTime.now()).hour;
  return h < 12 ? 'Good morning' : h < 17 ? 'Good afternoon' : 'Good evening';
}

/// Who may sign in on this build. 'admin' = web (Principal, Office); 'mobile' = APK (Teacher, Parent).
bool roleAllowed(String role, String audience) {
  switch (audience) {
    case 'admin':
      return role == 'PRINCIPAL' || role == 'OFFICE';
    case 'mobile':
      return role == 'TEACHER' || role == 'PARENT';
    default:
      return true;
  }
}

String roleLabel(String role) => const {'PRINCIPAL': 'Principal', 'OFFICE': 'Office', 'TEACHER': 'Teacher', 'PARENT': 'Parent'}[role] ?? role;
