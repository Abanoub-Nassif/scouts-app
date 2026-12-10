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
          taskId: 'lib-${l.id}', url: sourceOf(l), filename: '${l.id}.${_ext(l)}',
          baseDirectory: BaseDirectory.applicationDocuments, directory: 'downloads',
          updates: Updates.statusAndProgress, retries: 3, allowPause: true,
          displayName: fileNameFor(l),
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

  /// the bytes we keep offline. A video comes down through playableVideoUrl(), the same 720p
  /// copy the player streams, so a 100 MB upload never lands in full on the phone (the site does
  /// the same: dash.js dlURL() fetches playUrl(l.url) for a video).
  String sourceOf(LibItem l) => l.kind == 'video' ? l.playUrl : l.url;

  /// the real extension of the stored file, taken from the URL it is fetched from: a recording
  /// is .m4a, not .mp3, and a Cloudinary video arrives as mp4 whatever the upload was
  String extOfUrl(LibItem l) {
    final u = sourceOf(l);
    if (l.kind == 'video' && u.contains('f_mp4')) return 'mp4';
    final m = RegExp(r'\.([a-zA-Z0-9]{2,4})(?:\?|$)', caseSensitive: false).firstMatch(u);
    final e = (m?.group(1) ?? '').toLowerCase();
    const known = {'mp4', 'm4v', 'mov', 'webm', 'mkv', 'm4a', 'mp3', 'aac', 'wav', 'ogg', 'pdf'};
    return known.contains(e) ? e : _ext(l);
  }

  static const _mimes = {
    'mp4': 'video/mp4', 'm4v': 'video/mp4', 'mov': 'video/quicktime', 'webm': 'video/webm', 'mkv': 'video/x-matroska',
    'm4a': 'audio/mp4', 'mp3': 'audio/mpeg', 'aac': 'audio/aac', 'wav': 'audio/wav', 'ogg': 'audio/ogg', 'pdf': 'application/pdf',
  };

  /// The offline copy is the app's own, the user cannot see it. After a download the same
  /// file is written again into the phone's Download/Scouts through MediaStore, and the
  /// phone shows a notification saying where it went. Returns the visible path.
  Future<String?> export(LibItem l) async {
    if (kIsWeb) return null;
    final p = await pathOf(l);
    if (p == null) return null;
    final ext = extOfUrl(l);
    final name = '${fileNameFor(l)}.$ext';
    final mime = _mimes[ext] ?? 'application/octet-stream';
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
