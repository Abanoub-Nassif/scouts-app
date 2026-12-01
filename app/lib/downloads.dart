import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'data.dart';

/// local copies of library files (site: DL set + cache). Files live in the app's own folder, one per item id.
class Downloads extends ChangeNotifier {
  final Set<String> ids = {};
  final Map<String, double> progress = {};
  bool ready = kIsWeb; // web has no local storage here: nothing to wait for
  Directory? _dir;

  Future<Directory?> _folder() async {
    if (kIsWeb) return null;
    if (_dir != null) return _dir;
    final base = await getApplicationDocumentsDirectory();
    final d = Directory('${base.path}/downloads');
    if (!await d.exists()) await d.create(recursive: true);
    return _dir = d;
  }

  Future<void> init() async {
    try {
      final d = await _folder();
      if (d != null) {
        for (final f in d.listSync()) {
          if (f is File && !f.path.endsWith('.part')) ids.add(f.uri.pathSegments.last.split('.').first);
        }
      }
    } catch (_) {}
    ready = true;
    notifyListeners();
  }

  bool has(String id) => ids.contains(id);

  String _ext(LibItem l) => l.kind == 'pdf' ? 'pdf' : l.kind == 'video' ? 'mp4' : 'mp3';

  Future<String?> pathOf(LibItem l) async {
    final d = await _folder();
    if (d == null || !has(l.id)) return null;
    final f = File('${d.path}/${l.id}.${_ext(l)}');
    return await f.exists() ? f.path : null;
  }

  /// streams to a .part file with progress, then renames; returns false on any failure
  Future<bool> download(LibItem l) async {
    final d = await _folder();
    if (d == null || l.url.isEmpty || progress.containsKey(l.id)) return false;
    progress[l.id] = 0;
    notifyListeners();
    final part = File('${d.path}/${l.id}.${_ext(l)}.part');
    final client = http.Client();
    try {
      final res = await client.send(http.Request('GET', Uri.parse(l.url)));
      if (res.statusCode != 200) throw Exception('http ${res.statusCode}');
      final total = res.contentLength ?? 0;
      var got = 0;
      final sink = part.openWrite();
      await for (final chunk in res.stream) {
        sink.add(chunk);
        got += chunk.length;
        if (total > 0) { progress[l.id] = got / total; notifyListeners(); }
      }
      await sink.close();
      await part.rename('${d.path}/${l.id}.${_ext(l)}');
      ids.add(l.id);
      return true;
    } catch (_) {
      try { if (await part.exists()) await part.delete(); } catch (_) {}
      return false;
    } finally {
      client.close();
      progress.remove(l.id);
      notifyListeners();
    }
  }

  Future<void> remove(LibItem l) async {
    final d = await _folder();
    if (d == null) return;
    try { final f = File('${d.path}/${l.id}.${_ext(l)}'); if (await f.exists()) await f.delete(); } catch (_) {}
    ids.remove(l.id);
    notifyListeners();
  }
}

final downloads = Downloads();
