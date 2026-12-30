/// Server có chỗ trả giờ UTC không kèm "Z", nên chuỗi thiếu múi giờ được coi là UTC.
DateTime? parseDate(String? value) {
  if (value == null || value.isEmpty) return null;
  final zoned = RegExp(r'(Z|[+-]\d\d:?\d\d)$').hasMatch(value);
  return DateTime.tryParse(zoned || !value.contains('T') ? value : '${value}Z')
      ?.toLocal();
}

String _two(int n) => n.toString().padLeft(2, '0');

String formatDate(String? value) {
  final d = parseDate(value);
  return d == null ? '' : '${_two(d.day)}/${_two(d.month)}/${d.year}';
}

String formatTime(DateTime d) => '${_two(d.hour)}:${_two(d.minute)}';

String formatDateTime(String? value) {
  final d = parseDate(value);
  return d == null ? '' : '${formatDate(value)} ${formatTime(d)}';
}

String formatShort(String? value) {
  final d = parseDate(value);
  return d == null ? '' : '${_two(d.day)}/${_two(d.month)} ${formatTime(d)}';
}

String megabytes(num bytes) => (bytes / 1048576).toStringAsFixed(1);

/// So sánh tên file theo số: 1, 2, 10.
int compareNatural(String a, String b) {
  final parts = RegExp(r'\d+|\D+');
  final x = parts.allMatches(a.toLowerCase()).map((m) => m[0]!).toList();
  final y = parts.allMatches(b.toLowerCase()).map((m) => m[0]!).toList();
  for (var i = 0; i < x.length && i < y.length; i++) {
    final m = BigInt.tryParse(x[i]), n = BigInt.tryParse(y[i]);
    final c = m != null && n != null ? m.compareTo(n) : x[i].compareTo(y[i]);
    if (c != 0) return c;
  }
  return x.length.compareTo(y.length);
}

const _accents = {
  'a': 'àáạảãâầấậẩẫăằắặẳẵ',
  'e': 'èéẹẻẽêềếệểễ',
  'i': 'ìíịỉĩ',
  'o': 'òóọỏõôồốộổỗơờớợởỡ',
  'u': 'ùúụủũưừứựửữ',
  'y': 'ỳýỵỷỹ',
  'd': 'đ',
};
final _plain = {
  for (final e in _accents.entries)
    for (final c in e.value.split('')) c: e.key,
};

/// Bỏ dấu để sắp xếp tên truyện gần với thứ tự từ điển.
String sortKey(String s) =>
    s.toLowerCase().split('').map((c) => _plain[c] ?? c).join();
