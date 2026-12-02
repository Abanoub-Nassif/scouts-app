import 'package:background_downloader/background_downloader.dart';
import 'bg_dl.dart';
import 'dart:async';
import 'dart:io';
import 'package:crypto/crypto.dart' as crypto;
import 'package:flutter/foundation.dart' show compute, kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'site_tokens.dart';
import 'main.dart' show TapScale;

const _ch = MethodChannel('com.marmina.scouts/files');

enum _St { checking, downloading, verifying, ready, blocked, failed }

Future<String> _sha(String path) async => (await crypto.sha256.bind(File(path).openRead()).first).toString();

/// One shared update job per version (lives as long as the app process): the dialog only shows it.
/// Re-opening the screen attaches to the running job (same percentage as the notification),
/// never restarts it and never starts a second download.
class _Job extends ChangeNotifier {
  static final Map<String, _Job> _all = {};
  static _Job of(String version, String url, String sha256, int bytes) => _all.putIfAbsent(version, () => _Job._(version, url, sha256, bytes));
  _Job._(this.version, this.url, this.sha256, this.bytes) { total = bytes; }
  final String version, url, sha256;
  final int bytes;
  _St st = _St.checking;
  double prog = 0;
  int got = 0, total = 0;
  String? path, err;
  bool running = false;

  void set(void Function() f) { f(); notifyListeners(); }

  Future<String> _file() async {
    final d = Directory('${(await getApplicationSupportDirectory()).path}/updates');
    if (!d.existsSync()) d.createSync(recursive: true);
    return '${d.path}/scouts-v$version.apk';
  }

  Future<bool> _valid(String p) async {
    final f = File(p);
    if (!f.existsSync()) return false;
    if (bytes > 0 && f.lengthSync() != bytes) return false;
    if (sha256.isNotEmpty && (await _sha(p)) != sha256.toLowerCase()) return false;
    return true;
  }

  /// idempotent: while a run is active this does nothing
  Future<void> start() async {
    if (running) return;
    if (st == _St.ready || st == _St.verifying) return;
    running = true;
    try {
      if (kIsWeb) { set(() { st = _St.failed; err = 'التحديث من جوه التطبيق شغال على أندرويد بس'; }); return; }
      set(() { st = _St.checking; err = null; });
      final p = await _file();
      path = p;
      final live = await FileDownloader().taskForId('upd-$version');
      if (live == null) {
        // nothing is downloading: clean old files of other versions and a broken copy
        for (final e in File(p).parent.listSync()) { if (e is File && e.path != p) { try { e.deleteSync(); } catch (_) {} } }
        if (await _valid(p)) { set(() => st = _St.ready); return; }
        try { File(p).deleteSync(); } catch (_) {}
      }
      await _download(p);
    } catch (e) {
      set(() { st = _St.failed; err = _why(e); });
    } finally { running = false; }
  }

  String _why(Object e) {
    final s = '$e'.toLowerCase();
    if (s.contains('socket') || s.contains('host lookup') || s.contains('connection') || s.contains('timeout') || s.contains('timed out') || s.contains('clientexception')) return 'النت واقع أو ضعيف، جرّب تاني';
    if (s.contains('space') || s.contains('enospc')) return 'مفيش مساحة كفاية على الموبايل';
    return 'حصلت مشكلة في التنزيل';
  }

  Future<void> _download(String p) async {
    set(() { st = _St.downloading; if (prog <= 0 || prog >= 1) { prog = 0; got = 0; } total = bytes; });
    final f = File(p);
    final ok = await Bg.run(
      DownloadTask(
        taskId: 'upd-$version', url: url, filename: f.uri.pathSegments.last,
        baseDirectory: BaseDirectory.applicationSupport, directory: 'updates',
        updates: Updates.statusAndProgress, retries: 3, allowPause: true,
        displayName: 'تحديث كشافة مارمينا $version',
      ),
      (pr) { if (pr >= 0) set(() { prog = pr.clamp(0.0, 1.0); got = (total * prog).round(); }); },
    );
    if (!ok) throw 'HTTP failed';
    set(() { st = _St.verifying; prog = 1; });
    if (!await _valid(p)) { try { File(p).deleteSync(); } catch (_) {} throw 'الملف اتنزّل ناقص أو متغيّر، جرّب تاني'; }
    set(() => st = _St.ready);
  }
}

/// In-app update: looks for an already downloaded copy, otherwise downloads with progress,
/// then waits on "تثبيت الآن" (the user taps it) and opens Android's package installer.
class UpdateDialog extends StatefulWidget {
  final String version, url, sha256;
  final int bytes;
  final _St? demo; // harness only
  const UpdateDialog({super.key, required this.version, required this.url, required this.sha256, required this.bytes, this.demo});
  static Future<void> show(BuildContext c, {required String version, required String url, required String sha256, required int bytes}) =>
      showDialog<void>(context: c, barrierDismissible: false, builder: (_) => PopScope(canPop: false, child: Directionality(textDirection: TextDirection.rtl, child: UpdateDialog(version: version, url: url, sha256: sha256, bytes: bytes))));
  /// a download is already running (or finished and waiting to install): open it directly, same state as the notification
  static bool resumeIfActive(BuildContext c) {
    for (final j in _Job._all.values) {
      if (j.running || j.st == _St.downloading || j.st == _St.verifying || j.st == _St.ready) {
        show(c, version: j.version, url: j.url, sha256: j.sha256, bytes: j.bytes);
        return true;
      }
    }
    return false;
  }
  static Future<void> demoShow(BuildContext c, String state) =>
      showDialog<void>(context: c, barrierDismissible: false, builder: (_) => Directionality(textDirection: TextDirection.rtl, child: UpdateDialog(version: '1.0.3', url: 'x', sha256: '', bytes: 68842137, demo: {'dl': _St.downloading, 'ready': _St.ready, 'blocked': _St.blocked, 'failed': _St.failed}[state] ?? _St.checking)));
  @override
  State<UpdateDialog> createState() => _UpdateDialogState();
}

class _UpdateDialogState extends State<UpdateDialog> with WidgetsBindingObserver {
  _Job? job;
  _St _demoSt = _St.checking;
  double _demoProg = 0; int _demoGot = 0;
  _St get st => job?.st ?? _demoSt;
  set st(_St v) { if (job != null) { job!.set(() => job!.st = v); } else { _demoSt = v; } }
  double get prog => job?.prog ?? _demoProg;
  int get got => job?.got ?? _demoGot;
  int get total => job?.total ?? widget.bytes;
  String? get err => job?.err ?? 'تعذّر الاتصال';
  String? get path => job?.path;

  void _tick() { if (mounted) setState(() {}); }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (widget.demo != null) {
      _demoSt = widget.demo!; _demoProg = .42; _demoGot = (widget.bytes * .42).round();
    } else {
      job = _Job.of(widget.version, widget.url, widget.sha256, widget.bytes)..addListener(_tick);
      job!.start(); // no-op when a download is already running
    }
  }

  @override
  void dispose() { WidgetsBinding.instance.removeObserver(this); job?.removeListener(_tick); super.dispose(); }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) async {
    // back from the "install unknown apps" settings page
    if (s == AppLifecycleState.resumed && st == _St.blocked && widget.demo == null) {
      if (await _canInstall() && mounted) st = _St.ready;
    }
  }

  Future<bool> _canInstall() async { try { return await _ch.invokeMethod<bool>('canInstall') ?? false; } catch (_) { return false; } }

  Future<void> _install() async {
    if (widget.demo != null) return;
    if (!await _canInstall()) { if (mounted) setState(() => st = _St.blocked); return; }
    try {
      await _ch.invokeMethod<String>('installApk', {'path': path});
    } catch (e) {
      if (job != null) job!.set(() { job!.st = _St.failed; job!.err = 'مقدرتش أفتح المثبّت'; });
    }
  }

  Future<void> _settings() async { try { await _ch.invokeMethod<String>('openInstallSettings'); } catch (_) {} }

  String _mb(int b) => (b / 1048576).toStringAsFixed(1);

  Widget _btn(BuildContext c, String t, VoidCallback? onTap, {bool pri = false}) {
    final s = Site.of(c);
    return Expanded(child: TapScale(scale: .97, onTap: onTap, child: Opacity(opacity: onTap == null ? .5 : 1, child: Container(
      height: 46, alignment: Alignment.center,
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(14), gradient: pri ? s.priGrad : null, color: pri ? null : (s.dark ? const Color(0x12FFFFFF) : const Color(0xE6FFFFFF)), border: pri ? null : Border.all(color: s.line, width: 1.5)),
      child: Text(t, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: pri ? Colors.white : s.navy)),
    ))));
  }

  @override
  Widget build(BuildContext c) {
    final s = Site.of(c);
    final heading = TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: s.heading);
    final body = TextStyle(fontSize: 14, height: 1.7, color: s.muted);
    Widget content;
    List<Widget> actions;
    switch (st) {
      case _St.checking:
        content = Row(children: [const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 3)), const SizedBox(width: 14), Text('بنشوف لو النسخة نازلة قبل كده…', style: body)]);
        actions = [_btn(c, 'إلغاء', () => Navigator.pop(c))];
      case _St.downloading:
      case _St.verifying:
        final verifying = st == _St.verifying;
        content = Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(verifying ? 'بنتأكد من الملف…' : 'بينزّل النسخة ${widget.version}…', style: body),
          const SizedBox(height: 14),
          ClipRRect(borderRadius: BorderRadius.circular(8), child: LinearProgressIndicator(value: verifying ? null : prog, minHeight: 10, backgroundColor: s.line, color: s.dark ? const Color(0xFF8B7FFF) : s.navy)),
          const SizedBox(height: 10),
          Row(children: [Text('${(prog * 100).round()}٪', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: s.heading)), const Spacer(), Text('${_mb(got)} / ${_mb(total)} MB', textDirection: TextDirection.ltr, style: body)]),
        ]);
        actions = [_btn(c, 'كمّل في الخلفية', () { Navigator.pop(c); })];
      case _St.ready:
        content = Text('النسخة ${widget.version} اتنزّلت وجاهزة. دوس "تثبيت الآن" وبعدها "تثبيت" في شاشة أندرويد، والتطبيق هيتحدّث فوق القديم.', style: body);
        actions = [_btn(c, 'بعدين', () => Navigator.pop(c)), const SizedBox(width: 10), _btn(c, 'تثبيت الآن', _install, pri: true)];
      case _St.blocked:
        content = Text('أندرويد مانع التطبيق إنه يثبّت تحديثات. دوس "افتح الإعدادات" وفعّل "السماح من المصدر ده"، وارجع للتطبيق وهتلاقي زرار التثبيت جاهز.', style: body);
        actions = [_btn(c, 'بعدين', () => Navigator.pop(c)), const SizedBox(width: 10), _btn(c, 'افتح الإعدادات', _settings, pri: true)];
      case _St.failed:
        content = Text('${err ?? 'حصلت مشكلة'}\nجرّب تاني.', style: body);
        actions = [_btn(c, 'إغلاق', () => Navigator.pop(c)), const SizedBox(width: 10), _btn(c, 'جرّب تاني', kIsWeb || job == null ? null : () => job!.start(), pri: true)];
    }
    return AlertDialog(
      backgroundColor: s.dark ? const Color(0xFF16142B) : const Color(0xFFFFFAF0),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22), side: BorderSide(color: s.line)),
      title: Text('تحديث التطبيق ${widget.version}', style: heading),
      content: SizedBox(width: 300, child: content),
      actionsPadding: const EdgeInsets.fromLTRB(20, 4, 20, 18),
      actions: [Row(children: actions)],
    );
  }
}
