/// IP allowlist entries as the API accepts them (apps/api/src/modules/security/cidr.ts):
/// an IPv4/IPv6 address or a CIDR block. Used to validate the editor before
/// saving and to warn when the list would exclude the admin's own address —
/// the server enforces both again.
class Cidr {
  const Cidr._(this.v6, this.address, this.prefix);

  final bool v6;
  final BigInt address;
  final int prefix;

  int get bits => v6 ? 128 : 32;

  static Cidr? parse(String input) {
    final raw = input.trim();
    if (raw.isEmpty) return null;
    final slash = raw.indexOf('/');
    final host = slash < 0 ? raw : raw.substring(0, slash);
    final ip = parseIp(host);
    if (ip == null) return null;
    final max = ip.v6 ? 128 : 32;
    var prefix = max;
    if (slash >= 0) {
      final p = int.tryParse(raw.substring(slash + 1));
      if (p == null || p < 0 || p > max || raw.substring(slash + 1).contains(RegExp(r'[^0-9]'))) return null;
      prefix = p;
    }
    return Cidr._(ip.v6, ip.value, prefix);
  }

  bool contains(({bool v6, BigInt value}) ip) {
    if (ip.v6 != v6) return false;
    final shift = bits - prefix;
    return (ip.value >> shift) == (address >> shift);
  }
}

/// Parses an IPv4 or IPv6 address (IPv4-mapped IPv6 is folded to IPv4).
({bool v6, BigInt value})? parseIp(String input) {
  var s = input.trim();
  if (s.startsWith('[') && s.endsWith(']')) s = s.substring(1, s.length - 1);
  final zone = s.indexOf('%');
  if (zone >= 0) s = s.substring(0, zone);
  if (!s.contains(':')) {
    final v4 = _v4(s);
    return v4 == null ? null : (v6: false, value: v4);
  }
  final mapped = RegExp(r'^::ffff:(\d+\.\d+\.\d+\.\d+)$', caseSensitive: false).firstMatch(s);
  if (mapped != null) {
    final v4 = _v4(mapped.group(1)!);
    return v4 == null ? null : (v6: false, value: v4);
  }
  final v6 = _v6(s);
  return v6 == null ? null : (v6: true, value: v6);
}

BigInt? _v4(String s) {
  final parts = s.split('.');
  if (parts.length != 4) return null;
  var value = BigInt.zero;
  for (final p in parts) {
    if (p.isEmpty || p.length > 3 || p.contains(RegExp(r'[^0-9]'))) return null;
    final n = int.parse(p);
    if (n > 255) return null;
    value = (value << 8) | BigInt.from(n);
  }
  return value;
}

BigInt? _v6(String s) {
  var text = s;
  // A trailing dotted IPv4 counts as two groups.
  final dotted = RegExp(r'(\d+\.\d+\.\d+\.\d+)$').firstMatch(text);
  if (dotted != null) {
    final v4 = _v4(dotted.group(1)!);
    if (v4 == null) return null;
    final hi = (v4 >> 16).toRadixString(16);
    final lo = (v4 & BigInt.from(0xffff)).toRadixString(16);
    text = '${text.substring(0, dotted.start)}$hi:$lo';
  }
  final halves = text.split('::');
  if (halves.length > 2) return null;
  List<String> groups(String part) => part.isEmpty ? <String>[] : part.split(':');
  final head = groups(halves[0]);
  final tail = halves.length == 2 ? groups(halves[1]) : <String>[];
  final missing = 8 - head.length - tail.length;
  if (halves.length == 1 && missing != 0) return null;
  if (halves.length == 2 && missing < 1) return null;
  final all = [...head, for (var i = 0; i < (halves.length == 2 ? missing : 0); i++) '0', ...tail];
  var value = BigInt.zero;
  for (final g in all) {
    if (g.isEmpty || g.length > 4 || g.contains(RegExp(r'[^0-9a-fA-F]'))) return null;
    value = (value << 16) | BigInt.parse(g, radix: 16);
  }
  return value;
}

/// Entries of [list] that are not valid addresses or CIDR blocks.
List<String> invalidCidrs(Iterable<String> list) => [for (final e in list) if (Cidr.parse(e) == null) e];

/// Whether [ip] is admitted by [list]; an empty list admits everyone.
bool ipAllowedBy(String? ip, Iterable<String> list) {
  final entries = list.map(Cidr.parse).whereType<Cidr>().toList();
  if (entries.isEmpty) return true;
  final parsed = ip == null ? null : parseIp(ip);
  if (parsed == null) return false;
  return entries.any((c) => c.contains(parsed));
}
