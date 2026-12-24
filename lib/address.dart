/// What somebody typed as an address, made whole: `192.168.1.5:8000` is
/// `http://192.168.1.5:8000`. Null when it cannot be one.
String? readAddress(String typed) {
  final text = typed.trim();
  if (text.isEmpty || text.contains(RegExp(r'\s'))) return null;
  final uri = Uri.tryParse(text.contains('://') ? text : 'http://$text');
  if (uri == null || uri.host.isEmpty || (uri.scheme != 'http' && uri.scheme != 'https')) return null;
  final path = uri.path.replaceFirst(RegExp(r'/+$'), '');
  return '${uri.origin}$path';
}
