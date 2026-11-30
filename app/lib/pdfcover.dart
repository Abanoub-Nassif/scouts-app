import 'dart:async';
import 'dart:collection';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;
import 'package:pdfx/pdfx.dart';

/// A real PDF starts with "%PDF-". An error page (for example a JSON "deny"
/// message from the storage provider) does not, and must never be shown as the
/// document or rendered as a cover.
bool looksPdf(List<int> b) =>
    b.length >= 5 && b[0] == 0x25 && b[1] == 0x50 && b[2] == 0x44 && b[3] == 0x46 && b[4] == 0x2D;

/// the storage plan allows 10 MB files; anything far above that is not ours
const int maxPdfBytes = 25 * 1024 * 1024;
const int _keepFiles = 8;
const int _keepCovers = 24;

Directory _dir() => Directory('${Directory.systemTemp.path}/scouts-pdf');

class PdfFetchException implements Exception {
  final String why;
  PdfFetchException(this.why);
  @override
  String toString() => 'PdfFetchException($why)';
}

final Map<String, Future<File>> _inflight = {};

/// Streams the PDF to a file in the app cache (never holds it in memory),
/// checks the first bytes and the size, and reuses an earlier valid copy.
/// A copy that is not a PDF is deleted, so a failed download is never kept
/// or reported as a success.
Future<File> pdfFile(String url) {
  return _inflight.putIfAbsent(url, () async {
    try {
      return await _fetch(url);
    } finally {
      _inflight.remove(url);
    }
  });
}

Future<File> _fetch(String url) async {
  final dir = _dir();
  await dir.create(recursive: true);
  final name = sha1.convert(url.codeUnits).toString();
  final f = File('${dir.path}/$name.pdf');
  if (await f.exists()) {
    if (await _validFile(f)) { await f.setLastModified(DateTime.now()); return f; }
    await f.delete();
  }
  final tmp = File('${dir.path}/$name.part');
  final client = http.Client();
  try {
    final req = http.Request('GET', Uri.parse(url));
    final res = await client.send(req).timeout(const Duration(seconds: 30));
    if (res.statusCode != 200) throw PdfFetchException('http ${res.statusCode}');
    if ((res.contentLength ?? 0) > maxPdfBytes) throw PdfFetchException('too large');
    final sink = tmp.openWrite();
    var total = 0;
    var first = <int>[];
    try {
      await for (final chunk in res.stream.timeout(const Duration(seconds: 30))) {
        if (first.length < 5) first = [...first, ...chunk.take(5 - first.length)];
        if (first.length >= 5 && total == 0 && !looksPdf(first)) throw PdfFetchException('not a pdf');
        total += chunk.length;
        if (total > maxPdfBytes) throw PdfFetchException('too large');
        sink.add(chunk);
      }
    } finally {
      await sink.close();
    }
    if (total < 5 || !looksPdf(first)) throw PdfFetchException('not a pdf');
    await tmp.rename(f.path);
    unawaited(_trim());
    return f;
  } catch (_) {
    try { if (await tmp.exists()) await tmp.delete(); } catch (_) {}
    rethrow;
  } finally {
    client.close();
  }
}

Future<bool> _validFile(File f) async {
  try {
    final raf = await f.open();
    try {
      final b = await raf.read(5);
      return looksPdf(b);
    } finally {
      await raf.close();
    }
  } catch (_) {
    return false;
  }
}

/// keeps the cache folder small on a phone with little storage
Future<void> _trim() async {
  try {
    final files = _dir().listSync().whereType<File>().where((f) => f.path.endsWith('.pdf')).toList();
    if (files.length <= _keepFiles) return;
    files.sort((a, b) => a.lastModifiedSync().compareTo(b.lastModifiedSync()));
    for (final f in files.take(files.length - _keepFiles)) { try { f.deleteSync(); } catch (_) {} }
  } catch (_) {}
}

/// one cover at a time, so a screen of PDFs does not download and render
/// them all at once on a low-end phone
Future<void> _gate = Future.value();
Future<T> _serial<T>(Future<T> Function() job) {
  final done = Completer<T>();
  _gate = _gate.then((_) async {
    try { done.complete(await job()); } catch (e) { done.complete(null as T); }
  });
  return done.future;
}

final LinkedHashMap<String, Uint8List> _covers = LinkedHashMap();
final Map<String, DateTime> _failed = {};

/// Renders page one to a small JPEG on the device. Returns null when the file
/// cannot be fetched or is not a PDF (retried after two minutes).
Future<Uint8List?> pdfCover(String url) async {
  if (url.isEmpty) return null;
  final hit = _covers.remove(url);
  if (hit != null) { _covers[url] = hit; return hit; }
  final bad = _failed[url];
  if (bad != null && DateTime.now().difference(bad) < const Duration(minutes: 2)) return null;
  final out = await _serial<Uint8List?>(() async {
    try {
      final f = await pdfFile(url);
      final doc = await PdfDocument.openFile(f.path);
      try {
        final page = await doc.getPage(1);
        final w = page.width > 0 ? page.width : 600.0;
        final h = page.height > 0 ? page.height : 800.0;
        final scale = 360 / w;
        final img = await page.render(width: w * scale, height: h * scale, format: PdfPageImageFormat.jpeg, quality: 80);
        await page.close();
        return img?.bytes;
      } finally {
        await doc.close();
      }
    } catch (_) {
      return null;
    }
  });
  if (out == null) { _failed[url] = DateTime.now(); return null; }
  _failed.remove(url);
  _covers[url] = out;
  while (_covers.length > _keepCovers) { _covers.remove(_covers.keys.first); }
  return out;
}
