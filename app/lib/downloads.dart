import 'dart:async';
import 'dart:convert';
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
      await _loadExp();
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

  /// the phone's API level, asked once. 0 when it cannot be read, and the screens treat 0 as legacy: an unknown
  /// version never gets the benefit of the doubt about what this app can prove.
  int? _sdk;
  Future<int> androidSdk() async {
    if (_sdk != null) return _sdk!;
    try { _sdk = await _files.invokeMethod<int>('sdkInt') ?? 0; } catch (_) { _sdk = 0; }
    return _sdk!;
  }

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
    beginExport(l.id);
    try {
      return await _serial(l.id, () => _export(l));
    } finally {
      endExport(l.id);
    }
  }

  /// one job at a time per item: an export and a delete for the same clip can never interleave, so a copy
  /// written during a delete cannot be orphaned or wiped out of the record by the list rebuild.
  final Map<String, Future<void>> _locks = {};
  Future<T> _serial<T>(String id, Future<T> Function() body) async {
    final prev = _locks[id] ?? Future<void>.value();
    final gate = Completer<void>();
    _locks[id] = gate.future;
    try {
      await prev;
      return await body();
    } finally {
      gate.complete();
      if (identical(_locks[id], gate.future)) _locks.remove(id);
    }
  }

  /// items whose download-then-export is under way: deleting one then could leave a copy behind right after
  /// a successful delete, so the delete is refused until it finishes
  final Map<String, int> _busy = {};
  bool exporting(String id) => (_busy[id] ?? 0) > 0;
  void beginExport(String id) { _busy[id] = (_busy[id] ?? 0) + 1; notifyListeners(); }
  void endExport(String id) {
    final n = (_busy[id] ?? 1) - 1;
    if (n <= 0) { _busy.remove(id); } else { _busy[id] = n; }
    notifyListeners();
  }

  Future<String?> _export(LibItem l) async {
    if (kIsWeb) return null;
    final p = await pathOf(l);
    if (p == null) return null;
    final ext = extOfUrl(l);
    final name = '${fileNameFor(l)}.$ext';
    final mime = _mimes[ext] ?? 'application/octet-stream';
    try {
      final r = await _files.invokeMethod<String>('saveDownload', {'path': p, 'name': name, 'mime': mime});
      if (r != null && r.startsWith('saved|')) {
        /* «saved|<shown path>|<MediaStore uri, or the file path before Android 10>|<name it really got>|<notification id>».
           The identity of this exact copy is kept so a later delete points at it and at nothing else. */
        final parts = r.substring(6).split('|');
        /* only a video's copy is tracked: audio and PDF exports behave exactly as before */
        if (l.kind == 'video' && parts.length > 2 && parts[1].isNotEmpty) {
          int size = 0;
          try { size = await File(p).length(); } catch (_) {}
          final rec = <String, dynamic>{'ref': parts[1], 'name': parts[2].isNotEmpty ? parts[2] : name, 'size': size, 'nid': parts.length > 3 ? int.tryParse(parts[3]) ?? -1 : -1, 'sha': parts.length > 4 ? parts[4] : '', 'mt': parts.length > 5 ? int.tryParse(parts[5]) ?? 0 : 0};
          /* a copy with no size, no hash, or (before Android 10) no recorded modification time could never be
             proven ours later: it is not recorded, and it is taken back out now rather than left untracked */
          if (size <= 0 || '${rec['sha']}'.isEmpty) return await _rollback(l, rec);
          final list = _exp.putIfAbsent(l.id, () => []);
          list.add(rec);
          if (!await _saveExp()) {
            /* the copy cannot be tracked, and an untracked copy could never be removed safely: take it back out */
            list.remove(rec);
            if (list.isEmpty) _exp.remove(l.id);
            return await _rollback(l, rec);
          }
        }
        return parts[0];
      }
    } catch (_) {}
    return null;
  }

  /// Takes a fresh copy back out when it could not be tracked. The phone's answer decides what happens next:
  /// if the copy is really gone the export simply failed; if it is still there it stays in the record, so a
  /// later delete can still find it and nothing on the phone is left that this app cannot name.
  Future<String?> _rollback(LibItem l, Map<String, dynamic> rec) async {
    String res = '';
    try {
      res = await _files.invokeMethod<String>('deleteDownload', {'ref': rec['ref'], 'name': rec['name'], 'size': rec['size'], 'nid': rec['nid'], 'sha': rec['sha'], 'mt': rec['mt'] ?? 0}) ?? '';
    } catch (_) { res = ''; }
    if (res == 'removed' || res == 'absent' || res == 'none') return null;
    final list = _exp.putIfAbsent(l.id, () => []);
    list.add(rec);
    await _saveExp();
    return null;
  }

  /// every copy each export wrote into Download/Scouts (a retry or a second download adds one more), kept so a
  /// delete removes exactly those and not a file that merely has the same name. Downloads made before this
  /// record existed have no entry, and their exported copy is never guessed at.
  final Map<String, List<Map<String, dynamic>>> _exp = {};

  /// true when this app recorded at least one Download/Scouts copy of the item, i.e. a delete can remove it
  bool hasTrackedExport(String id) => (_exp[id] ?? const []).isNotEmpty;

  Future<File?> _expFile() async {
    if (kIsWeb) return null;
    final base = await getApplicationDocumentsDirectory();
    return File('${base.path}/scouts_exports.json');
  }

  Future<void> _loadExp() async {
    try {
      final f = await _expFile();
      if (f == null || !await f.exists()) return;
      final m = jsonDecode(await f.readAsString());
      if (m is Map) {
        m.forEach((k, v) {
          if (v is List) _exp['$k'] = [for (final e in v) if (e is Map) Map<String, dynamic>.from(e)];
        });
      }
    } catch (_) {
      /* records that cannot be read are never overwritten: the file is kept aside, so a later save cannot
         destroy copies this app can no longer name */
      try {
        final f = await _expFile();
        if (f != null && await f.exists()) await f.rename('${f.path}.bad');
      } catch (_) {}
    }
  }

  int _saveSeq = 0;
  Future<void> _writeChain = Future<void>.value();

  /// written through a temp file and renamed, so a crash mid-write cannot lose the earlier records.
  /// Writes are chained: two saves can never share a temp file or interleave.
  Future<bool> _saveExp() {
    final out = Completer<bool>();
    _writeChain = _writeChain.then((_) async {
      var ok = false;
      try {
        final f = await _expFile();
        if (f != null) {
          final t = File('${f.path}.${_saveSeq++}.tmp');
          await t.writeAsString(jsonEncode(_exp), flush: true);
          await t.rename(f.path);
          ok = true;
        }
      } catch (_) {
        ok = false;
      }
      out.complete(ok);
    });
    return out.future;
  }

  /// Deletes the offline copy and the Download/Scouts copies of one item that this app recorded.
  /// A recorded copy is removed only when the phone can prove it is still the object this app wrote. Never
  /// touches the library item, the originally picked file, or any other file.
  /// The answer is per copy, so the sentence the user reads is built from what really happened:
  /// app       - no copy of this app is left on the phone (false also when a delete was refused)
  /// removed   - recorded Download/Scouts copies this call deleted
  /// absent    - recorded copies the app looked for and did not find (reported as "not found", never as deleted)
  /// left      - recorded copies that are no longer what was written: replaced or changed, left alone for good
  /// unchecked - records whose file could not be verified (refused, invisible row, unreadable storage): these
  ///             say nothing about whether a file exists, and they are kept so the retry stays reachable
  /// manual    - records the app will not act on by itself (before Android 10 it cannot prove who wrote a file)
  /// A copy that could not be verified never blocks the app copy from going, and its record survives so the
  /// user can retry from the same screen instead of downloading the clip again.
  Future<({bool app, int removed, int absent, int left, int unchecked, int manual, bool busy})> deleteOffline(LibItem l) =>
      _serial(l.id, () => _deleteOffline(l));

  Future<({bool app, int removed, int absent, int left, int unchecked, int manual, bool busy})> _deleteOffline(LibItem l) async {
    if (exporting(l.id)) return (app: false, removed: 0, absent: 0, left: 0, unchecked: 0, manual: 0, busy: true);
    final recs = List<Map<String, dynamic>>.from(_exp[l.id] ?? const []);
    var removed = 0, absent = 0, leftAlone = 0, unchecked = 0, manual = 0;
    final settled = <Map<String, dynamic>>[];
    for (final rec in recs) {
      String res;
      try {
        res = await _files.invokeMethod<String>('deleteDownload', {
              'ref': '${rec['ref']}', 'name': '${rec['name']}', 'size': (rec['size'] as num?)?.toInt() ?? 0,
              'nid': (rec['nid'] as num?)?.toInt() ?? -1, 'sha': '${rec['sha'] ?? ''}', 'mt': (rec['mt'] as num?)?.toInt() ?? 0,
            }) ?? 'unknown';
      } catch (_) {
        res = 'unknown';
      }
      if (res == 'removed') { removed++; settled.add(rec); }
      else if (res == 'absent') { absent++; settled.add(rec); } // looked for and not found: nothing to retry
      else if (res == 'mismatch') { leftAlone++; settled.add(rec); } // not ours any more: no retry can change that
      else if (res == 'manual') { manual++; settled.add(rec); } // this Android version cannot prove ownership
      else { unchecked++; } // refused or unverifiable: the record stays so the retry stays reachable
    }
    final keep = [for (final r in recs) if (!settled.contains(r)) r];
    if (keep.isEmpty) { _exp.remove(l.id); } else { _exp[l.id] = keep; }
    if (recs.isNotEmpty) await _saveExp();
    /* the app copy goes even when an exported copy could not be verified: it is this app's own file and the user
       asked for it to be removed. The kept record is what makes the retry reachable from this screen. */
    var app = false;
    Directory? d;
    try { d = await _folder(); } catch (_) { d = null; }
    if (d != null) {
      final names = _appCopyNames(l);
      var stuck = 0;
      try {
        for (final f in d.listSync()) {
          if (f is! File) continue;
          final base = f.path.split('/').last;
          if (base.endsWith('.part')) continue; // a download still running is not a finished copy
          if (!names.contains(base)) continue; // exact name, never a prefix or a glob
          try { await f.delete(); } catch (_) {}
          if (await f.exists()) stuck++;
        }
      } catch (_) { stuck++; }
      app = stuck == 0;
    }
    if (app) { ids.remove(l.id); notifyListeners(); }
    return (app: app, removed: removed, absent: absent, left: leftAlone, unchecked: unchecked, manual: manual, busy: false);
  }

  /// The exact names this app can have kept for an item: its id, a dot, and one of the extensions it ever
  /// downloads. A closed set, so a delete can never reach a sibling item whose id starts the same way, a file
  /// another part of the app wrote, or a temp file.
  static const _appExt = {'mp4', 'm4v', 'mov', 'webm', 'mkv', 'm4a', 'mp3', 'aac', 'wav', 'ogg', 'pdf'};
  Set<String> _appCopyNames(LibItem l) => {for (final e in _appExt) '${l.id}.$e'};

  Future<void> remove(LibItem l) async {
    final d = await _folder();
    if (d == null) return;
    try { final f = File('${d.path}/${l.id}.${_ext(l)}'); if (await f.exists()) await f.delete(); } catch (_) {}
    ids.remove(l.id);
    notifyListeners();
  }
}

final downloads = Downloads();
