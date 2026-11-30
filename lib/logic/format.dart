// Numbers, money, sizes and dates as the app shows them.
//
// Money is an int of paise everywhere in the app. Prices are per box.

/// Groups digits the Indian way: 1,25,000.
String groupIndian(int value) {
  final negative = value < 0;
  final digits = value.abs().toString();
  if (digits.length <= 3) return negative ? '-$digits' : digits;
  final last3 = digits.substring(digits.length - 3);
  var rest = digits.substring(0, digits.length - 3);
  final parts = <String>[];
  while (rest.length > 2) {
    parts.insert(0, rest.substring(rest.length - 2));
    rest = rest.substring(0, rest.length - 2);
  }
  if (rest.isNotEmpty) parts.insert(0, rest);
  final grouped = '${parts.join(',')},$last3';
  return negative ? '-$grouped' : grouped;
}

/// Rupees from paise without the ₹ sign: 148, 1,105, 131.50.
String fmtNum(int paise) {
  final negative = paise < 0;
  final abs = paise.abs();
  final whole = abs ~/ 100;
  final fraction = abs % 100;
  final text = fraction == 0 ? groupIndian(whole) : '${groupIndian(whole)}.${fraction.toString().padLeft(2, '0')}';
  return negative ? '-$text' : text;
}

/// Rupees from paise with the ₹ sign, or a dash when there is no price.
String fmtRs(int? paise) => paise == null ? '—' : '₹${fmtNum(paise)}';

/// A plain decimal number without trailing zeros: 5, 2.5, 1.125. Whole part grouped the Indian way.
String fmtDec(double value, {int maxDecimals = 2}) {
  final negative = value < 0;
  final fixed = value.abs().toStringAsFixed(maxDecimals);
  final dot = fixed.indexOf('.');
  final whole = int.parse(dot < 0 ? fixed : fixed.substring(0, dot));
  var fraction = dot < 0 ? '' : fixed.substring(dot + 1);
  while (fraction.endsWith('0')) {
    fraction = fraction.substring(0, fraction.length - 1);
  }
  final text = fraction.isEmpty ? groupIndian(whole) : '${groupIndian(whole)}.$fraction';
  return negative && text != '0' ? '-$text' : text;
}

/// Weight per box: 1.05, 0.875.
String fmtKg(double kg) => fmtDec(kg, maxDecimals: 3);

/// A number typed by a person ("₹ 1,250", "12.5"). Null when empty, NaN when it isn't a number.
double? parseNum(String text) {
  final cleaned = text.replaceAll(RegExp(r'[₹,\s]'), '');
  if (cleaned.isEmpty) return null;
  final n = double.tryParse(cleaned);
  if (n == null || !n.isFinite) return double.nan;
  return n;
}

/// Rupees to paise.
int toPaise(double rupees) => (rupees * 100).round();

/// Paise for an input box: 148 or 131.5, no ₹ sign or grouping.
String paiseForInput(int? paise) {
  if (paise == null) return '';
  final whole = paise ~/ 100;
  final fraction = paise % 100;
  if (fraction == 0) return '$whole';
  final f = fraction % 10 == 0 ? '${fraction ~/ 10}' : fraction.toString().padLeft(2, '0');
  return '$whole.$f';
}

// ---------------- sizes ----------------

final _sizePattern = RegExp(r'^([\d.]+)\s*[x×*]\s*([\d.]+)$');

/// "6x25" → ["6", "25"]. A size without a length gives [size, ""].
List<String> sizeParts(String size) {
  final m = _sizePattern.firstMatch(size.trim().toLowerCase());
  if (m == null) return [size.trim(), ''];
  return [m.group(1)!, m.group(2)!];
}

/// "6x25" → "6×25" for showing.
String fmtSize(String size) {
  final p = sizeParts(size);
  return p[1].isEmpty ? size : '${p[0]}×${p[1]}';
}

/// "6 × 25" → "6x25" for storing.
String normSize(String size) {
  final p = sizeParts(size);
  return p[1].isEmpty ? size.trim() : '${p[0]}x${p[1]}';
}

/// The leading number of a text, like JavaScript's parseFloat; 0 when there is none.
double leadingNumber(String text) {
  final m = RegExp(r'^\s*(\d+(?:\.\d+)?|\.\d+)').firstMatch(text);
  return m == null ? 0 : double.parse(m.group(1)!);
}

// ---------------- names ----------------

/// Compares names the way people expect: ignores case, and "Shop 2" comes before "Shop 10".
int compareNames(String a, String b) {
  final x = a.toLowerCase();
  final y = b.toLowerCase();
  final chunk = RegExp(r'\d+|\D+');
  final xs = chunk.allMatches(x).map((m) => m.group(0)!).toList();
  final ys = chunk.allMatches(y).map((m) => m.group(0)!).toList();
  for (var i = 0; i < xs.length && i < ys.length; i++) {
    final p = xs[i];
    final q = ys[i];
    final pn = int.tryParse(p);
    final qn = int.tryParse(q);
    final c = (pn != null && qn != null) ? pn.compareTo(qn) : p.compareTo(q);
    if (c != 0) return c;
  }
  return xs.length.compareTo(ys.length);
}

/// A phone number for wa.me: digits only, with 91 in front of a 10-digit Indian mobile.
String waNumber(String phone) {
  var d = phone.replaceAll(RegExp(r'\D'), '');
  if (d.isEmpty) return '';
  if (d.length == 10) {
    d = '91$d';
  } else if (d.length == 11 && d.startsWith('0')) {
    d = '91${d.substring(1)}';
  }
  return d;
}

// ---------------- dates ----------------

const _monthsEn = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];
const _monthsGu = [
  'જાન્યુઆરી',
  'ફેબ્રુઆરી',
  'માર્ચ',
  'એપ્રિલ',
  'મે',
  'જૂન',
  'જુલાઈ',
  'ઑગસ્ટ',
  'સપ્ટેમ્બર',
  'ઑક્ટોબર',
  'નવેમ્બર',
  'ડિસેમ્બર',
];

/// "2026-12-01" → a date, or null.
DateTime? parseIsoDate(String text) {
  final m = RegExp(r'^(\d{4})-(\d{2})-(\d{2})').firstMatch(text.trim());
  if (m == null) return null;
  return DateTime(int.parse(m.group(1)!), int.parse(m.group(2)!), int.parse(m.group(3)!));
}

/// A date as "2026-12-01".
String isoDate(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// "1 Dec 2026" (short) or "1 December 2026" (long); Gujarati always "1 ડિસેમ્બર, 2026".
String fmtDate(DateTime d, String lang, {bool long = false}) {
  if (lang == 'gu') return '${d.day} ${_monthsGu[d.month - 1]}, ${d.year}';
  final month = _monthsEn[d.month - 1];
  return '${d.day} ${long ? month : month.substring(0, 3)} ${d.year}';
}

/// Formats a stored "2026-12-01" date; shows the text itself if it isn't a date.
String fmtIsoDate(String iso, String lang, {bool long = false}) {
  final d = parseIsoDate(iso);
  return d == null ? iso : fmtDate(d, lang, long: long);
}

/// Formats a moment stored as milliseconds since 1970.
String fmtMillis(int ms, String lang, {bool long = false}) => fmtDate(DateTime.fromMillisecondsSinceEpoch(ms), lang, long: long);

/// File sizes: 820 KB, 1.4 MB.
String fmtBytes(int n) => n >= 1048576 ? '${(n / 1048576).toStringAsFixed(1)} MB' : '${(n / 1024).round().clamp(1, 1024)} KB';
