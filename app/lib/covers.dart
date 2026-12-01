import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdfrx/pdfrx.dart';
import 'data.dart';
import 'downloads.dart';

/// first-page covers for PDF tiles (site: coverURL). One at a time, cached as small PNGs on disk.
class Covers extends ChangeNotifier {
  final Map<String, ui.Image> imgs = {};
  final Set<String> _tried = {};
  final List<LibItem> _q = [];
  bool _busy = false;
  Directory? _dir;

  ui.Image? of(String id) => imgs[id];

  Future<Directory?> _folder() async {
    if (kIsWeb) return null;
    if (_dir != null) return _dir;
    final base = await getApplicationDocumentsDirectory();
    final d = Directory('${base.path}/covers');
    if (!await d.exists()) await d.create(recursive: true);
    return _dir = d;
  }

  void want(List<LibItem> items) {
    for (final l in items) {
      if (l.kind != 'pdf' || l.url.isEmpty || imgs.containsKey(l.id) || _tried.contains(l.id)) continue;
      _tried.add(l.id);
      _q.add(l);
    }
    _pump();
  }

  Future<void> _pump() async {
    if (_busy) return;
    _busy = true;
    while (_q.isNotEmpty) {
      final l = _q.removeAt(0);
      try {
        await _one(l);
      } catch (_) {}
      // low-end phones: let the UI breathe between covers
      await Future.delayed(const Duration(milliseconds: 250));
    }
    _busy = false;
  }

  Future<void> _one(LibItem l) async {
    final d = await _folder();
    final f = d == null ? null : File('${d.path}/${l.id}.png');
    if (f != null && await f.exists()) {
      final im = await _decode(await f.readAsBytes());
      imgs[l.id] = im;
      notifyListeners();
      return;
    }
    final local = await downloads.pathOf(l);
    final doc = local != null ? await PdfDocument.openFile(local) : await PdfDocument.openUri(Uri.parse(l.url));
    try {
      final p = doc.pages.first;
      const w = 240.0;
      final r = await p.render(fullWidth: w, fullHeight: w * p.height / p.width);
      if (r == null) return;
      final im = await r.createImage();
      r.dispose();
      imgs[l.id] = im;
      notifyListeners();
      if (f != null) {
        final bd = await im.toByteData(format: ui.ImageByteFormat.png);
        if (bd != null) await f.writeAsBytes(bd.buffer.asUint8List());
      }
    } finally {
      doc.dispose();
    }
  }

  Future<ui.Image> _decode(Uint8List b) async {
    final c = await ui.instantiateImageCodec(b);
    return (await c.getNextFrame()).image;
  }
}

final covers = Covers();
