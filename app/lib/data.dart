import 'dart:async';
import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

const defaultStages = [
  {'k': 'a', 'm': 'أشبال', 'f': 'زهرات'},
  {'k': 'k', 'm': 'كشافة', 'f': 'مرشدات'},
  {'k': 'm', 'm': 'متقدم', 'f': 'رائدات'},
];

class Media {
  final String k, src, pid, provider, thumb, poster;
  Media(this.k, this.src, [this.pid = '', this.provider = '', this.thumb = '', this.poster = '']);
  /// the site treats everything that is not 'video' as an image (stored kinds vary: img, image, photo...)
  bool get isVideo => k == 'video';
  /// the site's thumbUrl() (cloud.js): a card takes a 640px copy instead of the
  /// original upload, and only a Cloudinary image is touched at all
  String get thumbUrl {
    if (thumb.isNotEmpty) return thumb;
    if (src.isEmpty || !src.contains('res.cloudinary.com') || !src.contains('/upload/')) return src;
    if (src.contains('/video/upload/')) return src;
    if (RegExp(r'/upload/[a-z]+[_,][^/]*/').hasMatch(src)) return src;
    return src.replaceFirst('/upload/', '/upload/f_auto,q_auto,w_640/');
  }
  /// what the player gets: a 720p copy instead of the original upload.
  /// A phone clip is several MB per 10 seconds at full size, so the original stalls on a weak
  /// connection; Cloudinary serves the smaller copy with byte ranges like any other file.
  String get playUrl => playableVideoUrl(src);
  /// site posterOf(): explicit poster, else a Cloudinary frame for videos
  String get posterUrl {
    if (poster.isNotEmpty) return poster;
    if (RegExp(r'res\.cloudinary\.com/.+/video/upload/').hasMatch(src)) {
      return src.replaceFirst('/video/upload/', '/video/upload/so_0.5,w_720/').replaceFirst(RegExp(r'\.(mp4|mov|webm|m4v)(\?.*)?$', caseSensitive: false), '.jpg');
    }
    return '';
  }
}

/// Cloudinary serves any size from the same URL. Videos used to be played exactly as uploaded,
/// which is what made a published clip stall; w_720 + q_auto:eco + h264/aac is the copy the
/// players get now (the site does the same in cloud.js playUrl()).
String playableVideoUrl(String u) {
  if (u.isEmpty || !u.contains('res.cloudinary.com') || !u.contains('/video/upload/')) return u;
  if (RegExp(r'/video/upload/[a-z]+[_,][^/]*/').hasMatch(u)) return u; // already transformed
  return u.replaceFirst('/video/upload/', '/video/upload/w_720,q_auto:eco,f_mp4,vc_h264/');
}

class Post {
  final String id, title, body, by, kind, stage;
  final int ts, pin, adm;
  final List<Media> media;
  Post({required this.id, this.title = '', this.body = '', this.by = '', this.kind = 'news', this.stage = 'all', this.ts = 0, this.pin = 0, this.adm = 0, this.media = const []});
  factory Post.from(String id, Map<String, dynamic> d) => Post(
        id: id,
        title: (d['t'] ?? '') as String,
        body: (d['body'] ?? '') as String,
        by: (d['by'] ?? '') as String,
        kind: (d['kind'] ?? 'news') as String,
        stage: (d['s'] ?? 'all') as String,
        ts: (d['ts'] ?? 0) is int ? (d['ts'] ?? 0) as int : 0,
        pin: (d['pin'] == true || d['pin'] == 1) ? 1 : 0,
        adm: (d['adm'] == true || d['adm'] == 1) ? 1 : 0,
        media: ((d['media'] as List?) ?? const []).map((m) => Media((m['k'] ?? 'img') as String, (m['url'] ?? '') as String, (m['pid'] ?? '') as String, (m['provider'] ?? '') as String, (m['thumb'] ?? '') as String, (m['poster'] ?? '') as String)).where((m) => m.src.isNotEmpty).toList(),
      );
}

class LibItem {
  final String id, title, kind, stage, url, poster, size, dur, pid, provider;
  final int pin, ts, pages, col;
  /// the library player streams this, not the original upload
  String get playUrl => playableVideoUrl(url);
  /// site posterOf(): the stored poster, else a frame Cloudinary pulls out of the clip
  String get posterUrl {
    if (poster.isNotEmpty) return poster;
    if (RegExp(r'res\.cloudinary\.com/.+/video/upload/').hasMatch(url)) {
      return url.replaceFirst('/video/upload/', '/video/upload/so_0.5,w_720/').replaceFirst(RegExp(r'\.(mp4|mov|webm|m4v)(\?.*)?$', caseSensitive: false), '.jpg');
    }
    return '';
  }
  LibItem({required this.id, this.title = '', this.kind = 'pdf', this.stage = 'all', this.url = '', this.poster = '', this.size = '', this.dur = '', this.pid = '', this.provider = '', this.pin = 0, this.ts = 0, this.pages = 0, this.col = 0});
  factory LibItem.from(String id, Map<String, dynamic> d) => LibItem(
        id: id,
        title: (d['t'] ?? '') as String,
        kind: (d['kind'] ?? 'pdf') as String,
        stage: (d['s'] ?? 'all') as String,
        url: (d['url'] ?? '') as String,
        poster: (d['poster'] ?? '') as String,
        size: (d['sz'] ?? '') as String,
        dur: (d['dur'] ?? '') as String,
        pid: (d['pid'] ?? '') as String,
        provider: (d['provider'] ?? '') as String,
        pin: (d['pin'] == true || d['pin'] == 1) ? 1 : 0,
        ts: (d['ts'] ?? 0) is int ? (d['ts'] ?? 0) as int : 0,
        pages: (d['pg'] ?? 0) is int ? (d['pg'] ?? 0) as int : 0,
        col: (d['col'] ?? 0) is num ? ((d['col'] ?? 0) as num).toInt().clamp(0, 3) : 0,
      );
}

/// A phone file name is not a title: UUIDs, IMG_/VID_ camera names, hashes, anything with an
/// extension. Those used to reach the library as the item's title because the save form
/// pre-filled itself from the picked file's name.
bool looksLikeFileId(String s) {
  final v = s.trim();
  if (v.isEmpty) return false;
  if (RegExp(r'\s').hasMatch(v)) return false;
  if (RegExp(r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$').hasMatch(v)) return true;
  if (RegExp(r'\.(mp4|mov|m4v|3gp|webm|mkv|m4a|mp3|aac|wav|ogg|pdf|jpe?g|png|heic)$', caseSensitive: false).hasMatch(v)) return true;
  if (RegExp(r'^(IMG|VID|PXL|AUD|SCREEN|REC)[-_ ]?\d', caseSensitive: false).hasMatch(v)) return true;
  if (v.length >= 18 && RegExp(r'^[0-9a-fA-F][0-9a-fA-F\-_]+$').hasMatch(v)) return true;
  return false;
}

/// What to show for a title: the stored title when a human wrote one, otherwise a readable
/// label and the item's date. The stored value is never changed.
String prettyTitle(String raw, {String kind = 'ملف', int ts = 0}) {
  final v = raw.trim();
  if (v.isNotEmpty && !looksLikeFileId(v)) return v;
  final d = ts > 0 ? DateTime.fromMillisecondsSinceEpoch(ts) : DateTime.now();
  return '$kind ${d.day}/${d.month}';
}

String ago(int ts) {
  if (ts == 0) return 'دلوقتي';
  var s = (DateTime.now().millisecondsSinceEpoch - ts) ~/ 1000;
  if (s < 1) s = 1;
  if (s < 60) return 'دلوقتي';
  if (s < 3600) return 'منذ ${s ~/ 60} دقيقة';
  if (s < 86400) return 'منذ ${s ~/ 3600} ساعة';
  if (s < 172800) return 'أمس';
  if (s < 2592000) return 'منذ ${s ~/ 86400} يوم';
  return 'منذ ${s ~/ 2592000} شهر';
}

/// what a library item shows as its name, in the app: never a raw file name
String prettyLibTitle(LibItem l) =>
    prettyTitle(l.title, kind: l.kind == 'audio' ? 'تسجيل' : l.kind == 'video' ? 'فيديو' : 'ملف', ts: l.ts);

/// Live data mirroring cloud.js: one snapshot per source, merged on read.
class AppData extends ChangeNotifier {
  Map<String, dynamic> me = {};
  List<Map<String, dynamic>> stages = defaultStages;
  final Map<String, List<Post>> _p = {};
  final Map<String, List<LibItem>> _l = {};
  final List<StreamSubscription> _subs = [];
  bool loaded = false;
  AppData();
  /// Preview data for screenshots and tests, no Firebase involved.
  @visibleForTesting
  bool demo = false;
  AppData.demo(Map<String, dynamic> member, List<Post> posts, List<LibItem> lib) {
    demo = true;
    me = member;
    _p['all'] = posts;
    _l['all'] = lib;
    loaded = true;
  }

  String get stageKey => (me['s'] ?? 'k') as String;
  String get gender => (me['g'] ?? 'm') as String;
  /// role label like the site: owner / big admin / stage leader / plain member
  String roleLabel(Map<String, dynamic> m, {bool stage = true}) {
    final f = (m['g'] ?? 'm') == 'f';
    switch (m['r']) {
      case 'owner': return f ? 'المالكة' : 'المالك';
      case 'super': return f ? 'أدمن كبيرة' : 'أدمن كبير';
      case 'stage': return stage ? '${f ? 'شفتان' : 'قائد'} مرحلة ${stageLabelOf(m)}' : (f ? 'شفتان' : 'قائد');
    }
    return 'عضو';
  }

  String stageLabelOf(Map<String, dynamic> m) {
    final k = (m['s'] ?? 'k') as String;
    if (k == 'all') return 'كل المراحل';
    final s = stages.where((x) => x['k'] == k);
    if (s.isEmpty) return k;
    final f = (m['g'] ?? 'm') == 'f';
    return ((f ? (s.first['f'] ?? s.first['m']) : s.first['m']) ?? k) as String;
  }

  /// name with the leader title in front, as the site shows it
  String titledName(Map<String, dynamic> m) {
    final n = (m['n'] ?? '') as String;
    final f = (m['g'] ?? 'm') == 'f';
    switch (m['r']) {
      case 'owner': return '${f ? 'المالكة' : 'المالك'} $n';
      case 'super': return '${f ? 'أدمن كبيرة' : 'أدمن كبير'} $n';
      case 'stage': return '${f ? 'شفتان' : 'القائد'} $n';
    }
    return n;
  }

  bool get isSuper => ['super', 'owner'].contains(me['r']);
  bool get isAdm => ['stage', 'super', 'owner'].contains(me['r']);

  String stageLabel(String k) {
    if (k == 'all') return 'كل المراحل';
    final s = stages.where((x) => x['k'] == k);
    if (s.isEmpty) return k;
    final g = gender == 'f' ? (s.first['f'] ?? s.first['m']) : s.first['m'];
    return (g ?? k) as String;
  }

  bool vis(Post n) => n.adm == 1 ? isAdm : (stageKey == 'all' || n.stage == 'all' || n.stage == stageKey);
  bool visLib(LibItem l) => l.stage == 'admins' ? isAdm : (stageKey == 'all' || l.stage == 'all' || l.stage == stageKey);

  List<Post> get posts {
    final m = <String, Post>{};
    for (final rows in _p.values) {
      for (final r in rows) { m[r.id] = r; }
    }
    final out = m.values.toList()..sort((a, b) => b.ts.compareTo(a.ts));
    return out.where(vis).toList();
  }

  List<LibItem> get library {
    final m = <String, LibItem>{};
    for (final rows in _l.values) {
      for (final r in rows) { m[r.id] = r; }
    }
    final out = m.values.toList()..sort((a, b) => b.ts.compareTo(a.ts));
    return out.where(visLib).toList();
  }

  void updateMe(String k, dynamic v) { me[k] = v; notifyListeners(); }

  Object? _enc(Object? o) => o is Timestamp ? o.millisecondsSinceEpoch : o.toString();

  /// keys start with sess_ so a sign-out wipes them with the session
  Future<void> _saveList(String key, QuerySnapshot<Map<String, dynamic>> sn) async {
    try {
      final rows = [for (final d in sn.docs) {'id': d.id, 'd': d.data()}];
      (await SharedPreferences.getInstance()).setString('sess_c_$key', jsonEncode(rows, toEncodable: _enc));
    } catch (_) {}
  }

  List<Map<String, dynamic>> _readList(SharedPreferences p, String key) {
    try {
      final raw = p.getString('sess_c_$key');
      if (raw == null) return const [];
      return [for (final r in jsonDecode(raw) as List) {'id': r['id'], 'd': Map<String, dynamic>.from(r['d'] as Map)}];
    } catch (_) { return const []; }
  }

  /// show what was saved last time on the very first frame
  Future<void> _restore() async {
    try {
      final p = await SharedPreferences.getInstance();
      final st = stageKey;
      var any = false;
      for (final v in {'all', st}) {
        final a = _readList(p, 'posts_$v');
        if (a.isNotEmpty) { _p[v] = a.map((r) => Post.from(r['id'] as String, r['d'] as Map<String, dynamic>)).where((x) => x.kind == 'news').toList(); any = true; }
        final b = _readList(p, 'library_$v');
        if (b.isNotEmpty) { _l[v] = b.map((r) => LibItem.from(r['id'] as String, r['d'] as Map<String, dynamic>)).toList(); any = true; }
      }
      if (isAdm) {
        final c = _readList(p, 'posts_admins');
        if (c.isNotEmpty) { _p['admins'] = c.map((r) => Post.from(r['id'] as String, r['d'] as Map<String, dynamic>)).toList(); any = true; }
      }
      final sj = p.getString('sess_c_stages');
      if (sj != null) { final l = jsonDecode(sj) as List; if (l.isNotEmpty) stages = l.map((e) => Map<String, dynamic>.from(e as Map)).toList(); }
      if (any) loaded = true;
    } catch (_) {}
  }

  Future<void> load(Map<String, dynamic> member) async {
    me = member;
    await _restore();
    notifyListeners();
    try {
      final c = await FirebaseFirestore.instance.collection('config').doc('app').get();
      final st = c.data()?['stages'];
      if (st is List && st.isNotEmpty) { stages = st.map((e) => Map<String, dynamic>.from(e as Map)).toList(); try { (await SharedPreferences.getInstance()).setString('sess_c_stages', jsonEncode(stages)); } catch (_) {} }
    } catch (_) {}
    watch();
    notifyListeners();
  }

  void watch() {
    for (final s in _subs) { s.cancel(); }
    _subs.clear();
    final st = stageKey;
    void pq(String val, String kind) {
      _subs.add(FirebaseFirestore.instance.collection(kind).where('s', isEqualTo: val).orderBy('ts', descending: true).limit(120).snapshots().listen((sn) {
        if (!sn.metadata.isFromCache || sn.docs.isNotEmpty) { _saveList('${kind}_$val', sn); }
        if (kind == 'library') {
          _l[val] = sn.docs.map((d) => LibItem.from(d.id, d.data())).toList();
        } else {
          _p[val] = sn.docs.map((d) => Post.from(d.id, d.data())).where((p) => p.kind == 'news').toList();
        }
        loaded = true;
        notifyListeners();
      }, onError: (_) {}));
    }

    pq('all', 'posts');
    pq(st, 'posts');
    pq('all', 'library');
    pq(st, 'library');
    if (isAdm) {
      _subs.add(FirebaseFirestore.instance.collection('posts').where('s', isEqualTo: 'admins').orderBy('ts', descending: true).limit(120).snapshots().listen((sn) {
        _saveList('posts_admins', sn);
        _p['admins'] = sn.docs.map((d) => Post.from(d.id, d.data())).toList();
        notifyListeners();
      }, onError: (_) {}));
    }
  }

  void stop() {
    for (final s in _subs) { s.cancel(); }
    _subs.clear();
    _p.clear();
    _l.clear();
  }

  @override
  void dispose() { stop(); super.dispose(); }
}
