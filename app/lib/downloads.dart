import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:background_downloader/background_downloader.dart';
import 'bg_dl.dart';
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
    try {
      final ok = await Bg.run(
        DownloadTask(
          taskId: 'lib-${l.id}', url: l.url, filename: '${l.id}.${_ext(l)}',
          baseDirectory: BaseDirectory.applicationDocuments, directory: 'downloads',
          updates: Updates.statusAndProgress, retries: 3, allowPause: true,
          displayName: prettyLibTitle(l),
        ),
        (p) { if (p >= 0) { progress[l.id] = p; notifyListeners(); } },
      );
      if (ok) ids.add(l.id);
      return ok;
    } catch (_) {
      return false;
    } finally {
      progress.remove(l.id);
      notifyListeners();
    }
  }

  static const _files = MethodChannel('com.marmina.scouts/files');

  /// The offline copy is the app's own, the user cannot see it. After a download the same
  /// file is written again into the phone's Download/Scouts through MediaStore, and the
  /// phone shows a notification saying where it went. Returns the visible path.
  Future<String?> export(LibItem l) async {
    if (kIsWeb) return null;
    final p = await pathOf(l);
    if (p == null) return null;
    final name = '${prettyLibTitle(l)}.${_ext(l)}';
    final mime = l.kind == 'video' ? 'video/mp4' : l.kind == 'pdf' ? 'application/pdf' : 'audio/mpeg';
    try {
      final r = await _files.invokeMethod<String>('saveDownload', {'path': p, 'name': name, 'mime': mime});
      if (r != null && r.startsWith('saved|')) return r.substring(6);
    } catch (_) {}
    return null;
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
