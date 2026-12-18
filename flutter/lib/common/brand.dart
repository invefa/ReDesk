const String kAppName = 'ReDesk';
const String kAppDeveloper = 'invefa';
const String kAppTagline = 'RustDesk, Refined.';
const bool kUseOfficialUpdateChannel = false;

final RegExp _urlPattern =
    RegExp(r'https?://[^\s]+|[\w.-]+\.(?:com|org|net|cn|io)(?:/[^\s]*)?');

String brandText(String text) {
  if (!text.contains('RustDesk')) return text;
  final buffer = StringBuffer();
  var cursor = 0;
  for (final match in _urlPattern.allMatches(text)) {
    if (match.start > cursor) {
      buffer.write(
          text.substring(cursor, match.start).replaceAll('RustDesk', kAppName));
    }
    buffer.write(match.group(0));
    cursor = match.end;
  }
  if (cursor < text.length) {
    buffer.write(text.substring(cursor).replaceAll('RustDesk', kAppName));
  }
  return buffer.toString();
}
