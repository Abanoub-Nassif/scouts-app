import 'dart:async';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:pdfx/pdfx.dart';

/// A real PDF starts with the five bytes "%PDF-". An error page (for example a
/// JSON "deny" message from the storage provider) does not, and must never be
/// handed to the phone's viewer or to the cover renderer.
bool looksPdf(Uint8List b) =>
    b.length >= 5 && b[0] == 0x25 && b[1] == 0x50 && b[2] == 0x44 && b[3] == 0x46 && b[4] == 0x2D;

final Map<String, Uint8List?> _covers = {};
final Set<String> _running = {};

/// Asks the storage provider for the first bytes only, so a blocked or broken
/// file is detected in a few bytes instead of a failed full download.
Future<bool> pdfDelivers(String url) async {
  if (url.isEmpty) return false;
  try {
    final r = await http
        .get(Uri.parse(url), headers: const {'Range': 'bytes=0-4'})
        .timeout(const Duration(seconds: 12));
    if (r.statusCode != 200 && r.statusCode != 206) return false;
    return looksPdf(r.bodyBytes);
  } catch (_) {
    return false;
  }
}

/// Renders page one of the PDF to a JPEG on the device, so a PDF that was
/// uploaded without a poster still shows a real cover. Returns null when the
/// file cannot be fetched or is not a PDF.
Future<Uint8List?> pdfCover(String url) async {
  if (url.isEmpty) return null;
  if (_covers.containsKey(url)) return _covers[url];
  if (_running.contains(url)) return null;
  _running.add(url);
  Uint8List? out;
  try {
    final r = await http.get(Uri.parse(url)).timeout(const Duration(seconds: 30));
    if (r.statusCode != 200) throw 'http ${r.statusCode}';
    final bytes = r.bodyBytes;
    if (!looksPdf(bytes)) throw 'not a pdf';
    final doc = await PdfDocument.openData(bytes);
    try {
      final page = await doc.getPage(1);
      final w = page.width > 0 ? page.width : 600.0;
      final h = page.height > 0 ? page.height : 800.0;
      final scale = 430 / w;
      final img = await page.render(
        width: w * scale,
        height: h * scale,
        format: PdfPageImageFormat.jpeg,
        quality: 85,
      );
      await page.close();
      out = img?.bytes;
    } finally {
      await doc.close();
    }
  } catch (_) {
    out = null;
  }
  _running.remove(url);
  _covers[url] = out;
  /* a failure is retried later instead of being cached forever */
  if (out == null) {
    Timer(const Duration(minutes: 2), () {
      if (_covers[url] == null) _covers.remove(url);
    });
  }
  return out;
}
