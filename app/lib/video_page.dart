import 'net_img.dart';
import 'dart:async';
import 'dart:io';
import 'dart:ui' show ImageFilter;
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show MethodChannel;
import 'package:url_launcher/url_launcher.dart';
import 'package:video_player/video_player.dart';
import 'data.dart';
import 'downloads.dart';
import 'photo.dart' show warmMedia;
import 'site_sheet.dart' show showSiteDialog;
import 'site_tokens.dart';
import 'main.dart' show TapScale;
import 'video_controls.dart';

/// site #pg-view for a video: top bar, 16:9 .vmedia, title, chips, play + download buttons, note
class VideoPage extends StatefulWidget {
  final LibItem l;
  final bool autoStart;
  const VideoPage(this.l, {super.key, this.autoStart = false});
  @override
  State<VideoPage> createState() => _VideoPageState();
}

class _VideoPageState extends State<VideoPage> {
  VideoPlayerController? v;
  bool failed = false, dlFailed = false;
  /// a tap while the first one is still opening must not build a second controller: the one it
  /// replaced would never be disposed
  bool _starting = false;
  /// the frame watchdog raised its warning: dropped again if the picture turns up late, which on a
  /// slow network it does
  bool _earlyWarn = false;
  String errDetail = '';
  /// the poster's own aspect, read from the picture itself: the frame takes it so no
  /// empty strip is left beside a clip that is not 16:9
  double? posterAr;
  /// which rung of the source ladder is open, in the words the error line uses
  String _rung = '';
  /// the light copy was already tried for this clip: it is a fallback, not a loop
  bool _triedLight = false;
  /// the controller the light rung retired and has not finished disposing: owned by the page so a
  /// page closed mid-handover still shuts its audio down
  VideoPlayerController? _retiring;
  /// the phone-visible path of the last export (Download/Scouts/...)
  String dlPath = '';
  /// the phone itself reports no connection (a local reading, no network round trip) and the clip
  /// was not on the phone: the one case where the failure is known to be that
  bool noNet = false;
  bool _hadLocal = false;

  Future<bool> _phoneOffline() async {
    try {
      final r = await Connectivity().checkConnectivity().timeout(const Duration(milliseconds: 800));
      return r.isEmpty || r.every((e) => e == ConnectivityResult.none);
    } catch (_) {
      return false;
    }
  }

  void _posterSize(int w, int h) {
    if (h <= 0 || w <= 0) return;
    final ar = w / h;
    if (posterAr != null && (posterAr! - ar).abs() < 0.002) return;
    if (!mounted) return;
    setState(() => posterAr = ar);
  }

  @override
  void initState() {
    super.initState();
    downloads.addListener(_ch);
    if (widget.autoStart) WidgetsBinding.instance.addPostFrameCallback((_) => _start());
  }

  void _ch() { if (mounted) setState(() {}); }

  @override
  void dispose() {
    posT?.cancel();
    downloads.removeListener(_ch);
    if (v != null) { VidPos.save(widget.l.id, v!); v!.dispose(); }
    /* the controller the light rung is replacing: a local would be lost here, and a player that
       outlives its page keeps its audio running with nothing on screen to stop it */
    _retiring?.dispose();
    _retiring = null;
    super.dispose();
  }

  Timer? posT;

  void _fullscreen() {
    if (v == null || !v!.value.isInitialized) return;
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => FullscreenVideo(v!, _start, total: _storedDur(widget.l))));
  }

  Future<void> _start() async {
    if (v != null) { v!.value.isPlaying ? await v!.pause() : await v!.play(); return; }
    if (_starting) return;
    _starting = true;
    final l = widget.l;
    try {
      final p = await downloads.pathOf(l);
      _hadLocal = p != null;
      noNet = false;
      /* the sources to try, in the order that is known to work on a phone: the upload itself, which
         is what this page played until the 720 copy arrived in 1.0.16, and then that copy. A player
         that refuses the transformed stream still opens the clip as it was uploaded */
      /* the stored URL is a field in a document, so it is checked like every other one before it can
         reach a player: https on the media host, nothing else */
      final orig = safeMediaUrl(l.url);
      final sources = <String>[
        if (orig.isNotEmpty) orig,
        if (l.playUrl.isNotEmpty && l.playUrl != orig) l.playUrl,
      ];
      /* nothing but an https URL on the media host ever reaches the player */
      if (p == null && sources.isEmpty) {
        if (mounted) setState(() { failed = true; errDetail = 'لينك الفيديو مش من Cloudinary'; v = null; });
        return;
      }
      /* a decoder failure arrives through the value, not as an exception from initialize(): without
         this the page keeps a black frame and never says what the player refused */
      void wire(VideoPlayerController c) {
        c.addListener(() {
          if (!mounted) return;
          /* the picture is there: a warning the watchdog raised was early, and it goes */
          if (_earlyWarn && c.value.size.width > 0) {
            setState(() { _earlyWarn = false; failed = false; errDetail = ''; });
            return;
          }
          final e = c.value.errorDescription;
          if (e != null && e.isNotEmpty && !failed) {
            setState(() { failed = true; errDetail = e.length > 140 ? e.substring(0, 140) : e; });
            return;
          }
          setState(() {});
        });
      }
      /* a Cloudinary copy that has not been rendered yet streams with no byte ranges, and a player
         can then refuse it outright: a failure on the copy is retried once after one request that
         renders it (the site does the same in cloud.js prewarm) */
      Future<VideoPlayerController> open(String src, {required bool copy}) async {
        for (var attempt = 0; ; attempt++) {
          final c = VideoPlayerController.networkUrl(Uri.parse(src));
          v = c;
          wire(c);
          if (mounted) setState(() {});
          try {
            await c.initialize();
            _rung = copy ? 'نسخة ٧٢٠' : 'الأصلي';
            return c;
          } catch (e) {
            await c.dispose();
            v = null;
            if (!copy || attempt > 0) rethrow;
            await warmMedia(src);
          }
        }
      }

      VideoPlayerController? ctl;
      Object? lastErr;
      /* the watchdog's patience depends on where the clip comes from, not on whether a local copy was
         there at all: a local file that failed and sent the page to the network is a network clip */
      var usedLocal = false;
      if (p != null) {
        final c = VideoPlayerController.file(File(p));
        v = c;
        wire(c);
        try {
          await c.initialize();
          ctl = c;
          usedLocal = true;
          _rung = 'ملف على الجهاز';
        } catch (e) {
          lastErr = e;
          await c.dispose();
          v = null;
        }
      }
      for (var i = 0; ctl == null && i < sources.length; i++) {
        try {
          ctl = await open(sources[i], copy: sources[i] != orig);
        } catch (e) {
          lastErr = e;
        }
      }
      if (ctl == null) throw lastErr ?? 'مفيش مصدر بيفتح';
      /* the page was closed while the ladder was still trying: nothing here may touch the State or
         start the position timer, or the timer outlives the page */
      if (!mounted) { await ctl.dispose(); return; }
      /* a source opened: any failure the page was carrying belongs to the attempt that lost */
      if (failed) setState(() { failed = false; errDetail = ''; _earlyWarn = false; });
      final last = await VidPos.load(l.id);
      if (last > Duration.zero && last < ctl.value.duration) await ctl.seekTo(last);
      posT = Timer.periodic(const Duration(seconds: 5), (_) { if (v != null) VidPos.save(l.id, v!); });
      await ctl.play();
      /* a player can prepare a clip and paint no frame: the page then stays black while the sound
         runs. Four seconds after play, a player with no picture size or a position that never moved
         says so on screen, with the numbers, instead of nothing */
      /* a local file is on the disk, so it either opens at once or not at all: four seconds. A
         network copy has to be fetched first, so it gets eight, and a player that is still filling
         its buffer is given another go rather than being called broken */
      final watched = ctl;
      var tries = 0;
      void watch() {
        final wait = tries == 0 ? (usedLocal ? 4 : 8) : 6;
        Future<void>.delayed(Duration(seconds: wait), () async {
          if (!mounted || v != watched) return;
          final val = watched.value;
          /* the size comes from the track header, before a frame is decoded, so a non-zero size is
             not proof of a picture: the decoder's own rendered count is. Both are read here, and the
             error line carries them, so one screenshot answers what logcat would have answered */
          // the texture id is the plugin's own key for this player; the only public way to name it
          // ignore: invalid_use_of_visible_for_testing_member
          final ctr = await _counterLine(watched.textureId);
          if (!mounted || v != watched) return;
          final m = RegExp(r'مرسوم (\d+)').firstMatch(ctr);
          final noFrame = m != null && m.group(1) == '0';
          if (val.size.width > 0 && !noFrame) {
            if (_earlyWarn && !failed) setState(() => _earlyWarn = false);
            return;
          }
          if (val.isBuffering && tries < 2) { tries++; watch(); return; }
          setState(() {
            _earlyWarn = true;
            failed = true;
            errDetail = 'مفيش صورة — $_rung، ${val.size.width.round()}×${val.size.height.round()}، '
                '${val.position.inSeconds}ث، شغال ${val.isPlaying ? 'أيوة' : 'لأ'}$ctr';
          });
          /* no picture from this rung: the light copy is the last thing to try, and it is the one
             that paints when the decoder, not the tree, is what refused the stream */
          unawaited(_openLight());
        });
      }
      watch();
      if (mounted) setState(() {});
    } catch (e) {
      final d = '$e'.replaceAll(RegExp(r'https?://\S+'), '').trim();
      /* only a clip with no copy on the phone can fail for lack of a connection */
      final off = !_hadLocal && await _phoneOffline();
      if (mounted) setState(() { failed = true; noNet = off; errDetail = off ? '' : (d.length > 140 ? d.substring(0, 140) : d); v = null; });
    } finally {
      _starting = false;
    }
  }

  /// the decoder's own numbers. The size Flutter is told comes from the track header, before a
  /// single frame is decoded, so only these counts say whether a picture ever reached the surface:
  /// a page that is black with the sound running shows rendered=0 here and nothing else can.
  static const _diag = MethodChannel('scouts/vpdiag');
  Future<String> _counterLine(int id) async {
    try {
      final m = await _diag.invokeMapMethod<String, dynamic>('counters', {'textureId': id});
      if (m == null || m['available'] != true) return '';
      return '، مقروء ${m['decoded']} مرسوم ${m['rendered']} مسقوط ${m['dropped']}';
    } catch (_) {
      return '';
    }
  }

  /// the light copy: 480 wide, baseline 3.0, AAC. The profile and the level every decoder can open,
  /// so a phone whose hardware decoder refuses the uploaded stream still has something to play.
  String _lightUrl(String u) {
    if (u.isEmpty || !u.contains('res.cloudinary.com') || !u.contains('/video/upload/')) return '';
    if (u.contains('/video/upload/c_') || u.contains('/video/upload/w_')) return '';
    return u.replaceFirst('/video/upload/', '/video/upload/c_scale,w_480,q_auto:eco,vc_h264:baseline:3.0,ac_aac,f_mp4/');
  }

  /// the last rung: after the watchdog waited and no picture arrived, reopen the same clip from the
  /// light copy. This is the rung that can paint when the decoder, not the tree, is the problem.
  Future<void> _openLight() async {
    if (_triedLight) return;
    _triedLight = true;
    final light = _lightUrl(safeMediaUrl(widget.l.url));
    if (light.isEmpty) return;
    if (mounted) setState(() { _rung = 'النسخة الخفيفة'; failed = false; errDetail = ''; _earlyWarn = false; });
    final old = v;
    _retiring = old;
    final c = VideoPlayerController.networkUrl(Uri.parse(light));
    v = c;
    c.addListener(() { if (mounted) setState(() {}); });
    try {
      await c.initialize();
      if (!mounted) {
        /* the page is gone: nothing here may keep a player alive */
        await c.dispose();
        if (identical(_retiring, old)) { try { await old?.dispose(); } catch (_) {} _retiring = null; }
        return;
      }
      await c.play();
      try { await old?.dispose(); } catch (_) {}
      if (identical(_retiring, old)) _retiring = null;
      if (mounted) setState(() { failed = false; errDetail = ''; });
    } catch (e) {
      try { await c.dispose(); } catch (_) {}
      /* the light copy did not open: the rung before it goes back in charge and keeps its owner */
      if (v == c) v = old;
      if (identical(_retiring, old)) _retiring = null;
      final d = '$e'.replaceAll(RegExp(r'https?://\S+'), '').trim();
      if (mounted) setState(() { failed = true; errDetail = d.length > 120 ? d.substring(0, 120) : d; });
    }
  }

  /// the shape of the frame: the poster's own ratio, else the size stored with the item. Never
  /// the player's: a stream that has not reported its size answers NaN, and a frame laid out at
  /// NaN draws nothing at all, which is the black box with the sound playing.
  double? get _frameAspect {
    final pa = posterAr;
    if (pa != null && pa.isFinite && pa > 0.05) return pa;
    final l = widget.l;
    if (l.w > 0 && l.h > 0) return l.w / l.h;
    return null; // VideoFrame falls back to 16:9
  }

  /// the length stored with the item ('0:04', '1:02:03'): shown while the stream reports 0:00
  static Duration? _storedDur(LibItem l) {
    final parts = l.dur.split(':').map((x) => int.tryParse(x.trim()) ?? -1).toList();
    if (parts.isEmpty || parts.any((x) => x < 0)) return null;
    var secs = 0;
    for (final p in parts) { secs = secs * 60 + p; }
    return secs > 0 ? Duration(seconds: secs) : null;
  }

  Widget _chip(SiteTheme t, String s, {bool ok = false, IconData? icon}) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 4),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(999),
          color: ok ? (t.dark ? const Color(0x2646C882) : const Color(0x241E8C5A)) : (t.dark ? const Color(0x298B7DFF) : const Color(0x142D2563)),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (icon != null) ...[Icon(icon, size: 14, color: ok ? (t.dark ? const Color(0xFF7EE29A) : const Color(0xFF17724A)) : (t.dark ? const Color(0xFFC9C2FF) : t.navy)), const SizedBox(width: 4)],
          Text(s, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, height: 1.5, color: ok ? (t.dark ? const Color(0xFF7EE29A) : const Color(0xFF17724A)) : (t.dark ? const Color(0xFFC9C2FF) : t.navy))),
        ]),
      );

  /// asks first, then removes this video's offline copy and its Download/Scouts copy. The library item,
  /// the file the admin picked and every other file stay. Says plainly what was and was not removed.
  Future<void> _confirmDelete() async {
    final tracked = downloads.hasTrackedExport(widget.l.id);
    final hasAppCopy = downloads.has(widget.l.id);
    /* before Android 10 the app will not delete a shared copy at all: said up front, not after the fact */
    final legacy = await downloads.androidSdk() < 29;
    /* the screen can be closed while the version is being read: the dialog must not be opened against a
       context that no longer has a tree behind it */
    if (!mounted) return;
    const manualNote = '\n\nعلى أندرويد قديم (قبل 10) مش هقدر أمسح نسخة Download/Scouts، وهسيبها لك تمسحها من تطبيق الملفات.';
    final yes = await showSiteDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('تمسح الفيديو من الموبايل؟'),
        content: Text((!hasAppCopy
                ? 'مفيش تحميل في التطبيق. هحاول أمسح السجل اللي عندي لنسخة Download/Scouts، وهتتمسح بس لو قدرت أتأكد إنها هي. الفيديو هيفضل في المكتبة.'
                : tracked
                    ? 'هيتمسح التحميل من التطبيق، ونسخته في Download/Scouts هتتمسح كمان لو قدرت أتأكد إنها هي. الفيديو هيفضل في المكتبة وتقدر تنزّله تاني.'
                    : 'هيتمسح التحميل من التطبيق بس. نسخة Download/Scouts (لو موجودة) مش متسجّلة عندي فهتفضل زي ما هي وتقدر تمسحها من تطبيق الملفات. الفيديو هيفضل في المكتبة.') +
            (tracked && legacy ? manualNote : ''), style: const TextStyle(height: 1.6)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('إلغاء')),
          TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('حذف', style: TextStyle(color: Color(0xFFE5484D), fontWeight: FontWeight.w800))),
        ],
      ),
    );
    if (yes != true || !mounted) return;
    final r = await downloads.deleteOffline(widget.l);
    if (!mounted) return;
    if (r.app) setState(() => dlPath = '');
    /* every sentence comes from the per-copy answer: what the app copy did, and what each recorded copy did.
       A copy the app could not see is never called deleted, and a copy it could not prove is never called removed. */
    final String msg;
    if (r.busy) {
      msg = 'استنى التحميل يخلص الأول، وبعدين امسح.';
    } else if (!r.app) {
      msg = 'مقدرتش أمسح نسخة التطبيق، جرّب تاني.'
          '${r.removed > 0 ? ' (تمسح ${r.removed} نسخة من Download/Scouts.)' : ''}';
    } else if (r.unchecked > 0) {
      msg = 'اتمسح من التطبيق. فيه ${r.unchecked} سجل لنسخة في Download/Scouts مقدرتش أتحقق منه، فسبته زي ما هو. تقدر تجرب تمسحه تاني من نفس الشاشة، أو تمسحه بنفسك من تطبيق الملفات.';
    } else if (r.manual > 0) {
      msg = 'اتمسح من التطبيق. فيه ${r.manual} سجل لنسخة في Download/Scouts مش هلمسه، لأن أندرويد القديم مش بيسمحلي أتأكد إنه بتاعي. امسحه من تطبيق الملفات لو عايز.';
    } else if (r.left > 0) {
      msg = 'اتمسح من التطبيق. فيه ${r.left} نسخة في Download/Scouts اتغيّرت أو مش هي اللي نزّلتها فسبتها زي ما هي.';
    } else if (r.removed > 0 && r.absent > 0) {
      msg = 'اتمسح من التطبيق. مسحت ${r.removed} نسخة من Download/Scouts و${r.absent} مش لاقيها دلوقتي.';
    } else if (r.removed > 0) {
      msg = 'اتمسح من التطبيق ومن Download/Scouts.';
    } else if (r.absent > 0) {
      msg = 'اتمسح من التطبيق. نسخة Download/Scouts مش لاقيها دلوقتي.';
    } else {
      msg = 'اتمسح من التطبيق. نسخة Download/Scouts مش متسجّلة عندي فسبتها من غير ما أخمّن، امسحها من تطبيق الملفات لو عايز.';
    }
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content: Text(msg)));
  }

  Widget _btn(SiteTheme t, String label, VoidCallback? onTap, {bool pri = false, double? prog, bool done = false, bool danger = false}) => TapScale(
        scale: .965,
        onTap: onTap,
        child: Container(
          height: 52, alignment: Alignment.center, clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            gradient: pri ? t.priGrad : null,
            color: pri ? null : (t.dark ? const Color(0x12FFFFFF) : const Color(0xE6FFFFFF)),
            border: pri ? null : Border.all(color: t.line, width: 1.5),
            boxShadow: pri ? const [BoxShadow(color: Color(0x3D2D2563), blurRadius: 24, offset: Offset(0, 12))] : null,
          ),
          child: Stack(alignment: Alignment.center, children: [
            if (prog != null) Positioned.fill(child: Align(alignment: AlignmentDirectional.centerStart, child: FractionallySizedBox(widthFactor: prog.clamp(0.0, 1.0), child: Container(color: const Color(0x294A3D99))))),
            if (danger)
              Row(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.delete_outline_rounded, size: 19, color: Color(0xFFE5484D)),
                const SizedBox(width: 6),
                Text(label, style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: Color(0xFFE5484D))),
              ])
            else
              Text(label, style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: pri ? Colors.white : (t.dark ? const Color(0xFFD4CFFF) : t.navy))),
          ]),
        ),
      );

  @override
  Widget build(BuildContext c) {
    final t = Site.of(c);
    final l = widget.l;
    final navyT = t.dark ? const Color(0xFFD4CFFF) : t.navy;
    final ready = v != null && v!.value.isInitialized;
    final playing = ready && v!.value.isPlaying;
    final saved = downloads.has(l.id);
    /* a recorded Download/Scouts copy with no app copy left is retried from its own control below, so a normal
       download and the retry of the record are both reachable and neither replaces the other */
    final pending = downloads.hasTrackedExport(l.id);
    final prog = downloads.progress[l.id];
    final dlLabel = prog != null ? 'بينزّل… ${(prog * 100).round()}٪' : saved ? 'حذف' : dlFailed ? 'فشل، جرّب تاني' : 'تحميل';
    /* where the phone's own copy landed, after a download */
    final poster = l.posterUrl;
    final note = !failed
        ? ''
        : noNet
            ? 'مفيش نت، والفيديو ده مش محمّل على الموبايل. اتصل بالنت أو نزّله الأول وانت أونلاين.'
            : 'الفيديو مش راضي يشتغل دلوقتي، جرّب تاني بعد شوية.';
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Column(children: [
        ClipRRect(
          borderRadius: const BorderRadius.vertical(bottom: Radius.circular(20)),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
            child: Container(
              decoration: BoxDecoration(
                gradient: t.dark ? const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xCC080712), Color(0x80080712)]) : null,
                color: t.dark ? null : const Color(0xE0FFFAF0),
                border: t.dark ? const Border(bottom: BorderSide(color: Color(0x0FFFFFFF))) : null,
              ),
              padding: const EdgeInsets.fromLTRB(M.padX, 12, M.padX, 10),
              child: SafeArea(
                bottom: false,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 44),
                  child: Row(children: [
                    TapScale(
                      scale: .88,
                      onTap: () => Navigator.of(c).pop(),
                      child: Container(
                        width: 40, height: 40, alignment: Alignment.center,
                        decoration: BoxDecoration(shape: BoxShape.circle, color: t.dark ? const Color(0x12FFFFFF) : const Color(0xBFFFFFFF), border: Border.all(color: t.line)),
                        child: Icon(Icons.arrow_forward, size: 20, color: navyT),
                      ),
                    ),
                    Expanded(child: Text('فيديو', textAlign: TextAlign.center, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: navyT, height: 1.4))),
                    const SizedBox(width: 40),
                  ]),
                ),
              ),
            ),
          ),
        ),
        Expanded(
          child: ListView(padding: const EdgeInsets.fromLTRB(M.padX, 18, M.padX, 30), children: [
            Container(
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(20), boxShadow: const [BoxShadow(color: Color(0x3D2D2563), blurRadius: 30, offset: Offset(0, 14))]),
              clipBehavior: Clip.antiAlias,
              child: AspectRatio(
                /* the 1.0.9 tree, restored: the Container's own clip, then the black box, the poster
                   and the player, with nothing in between. VideoFrame put a LayoutBuilder, a
                   SizedBox, a Center and a second ClipRRect on top of the video texture, and video
                   played here up to 1.0.9 and not after the tree changed. The ratio is the
                   document's own shape so a portrait clip stays portrait, 16:9 when it does not say */
                /* the height cap VideoFrame used to give, kept without a wrapper: the frame ratio is
                   clamped, so a very tall clip is letterboxed instead of pushing the page off screen.
                   The inner AspectRatio still draws the clip in its real shape */
                aspectRatio: (_frameAspect ?? 16 / 9).clamp(0.75, 2.4),
                child: Stack(fit: StackFit.expand, children: [
                  const ColoredBox(color: Colors.black),
                  /* 1.0.9 mounted the poster only until the player was ready: an image mounted under
                     the texture for the whole session is what 1.0.17 added and 1.0.24 kept */
                  if (poster.isNotEmpty && !ready)
                    NetImg(poster, fit: BoxFit.cover, alignment: Alignment.center, error: const SizedBox.shrink(), onSize: _posterSize),
                  if (ready)
                    Center(child: AspectRatio(aspectRatio: safeAspect(v!.value, fallback: _frameAspect ?? 16 / 9), child: VideoPlayer(v!))),
                  if (!ready)
                    GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: l.url.isEmpty ? null : _start,
                      child: Center(
                        child: Container(
                          width: 58, height: 58, alignment: Alignment.center,
                          decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xEDFFFFFF), boxShadow: [BoxShadow(color: Color(0x47000000), blurRadius: 18, offset: Offset(0, 8))]),
                          child: v != null
                              ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2.5, color: Color(0xFF2D2563)))
                              : Icon(Icons.play_arrow_rounded, size: 34, color: t.navy),
                        ),
                      ),
                    ),
                  if (ready) VideoControls(c: v!, full: false, onFullscreen: _fullscreen, onStart: _start, total: _storedDur(l)),
                ]),
              ),
            ),
            const SizedBox(height: 16),
            Text(prettyTitle(l.title, kind: 'فيديو', ts: l.ts).isEmpty ? 'فيديو' : prettyTitle(l.title, kind: 'فيديو', ts: l.ts), style: TextStyle(fontSize: 19, height: 1.5, fontWeight: FontWeight.w800, color: t.dark ? const Color(0xFFD9D4FF) : t.navy)),
            const SizedBox(height: 12),
            Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
              _chip(t, 'فيديو'),
              if (l.size.isNotEmpty) _chip(t, l.size),
              if (l.dur.isNotEmpty) _chip(t, l.dur),
              if (saved) _chip(t, 'بدون نت', ok: true, icon: Icons.offline_pin_rounded),
            ]),
            const SizedBox(height: 14),
            Row(children: [
              Expanded(child: _btn(t, playing ? 'إيقاف الآن' : 'شغّل الآن', l.url.isEmpty ? null : _start, pri: true)),
              const SizedBox(width: 10),
              Expanded(child: _btn(t, dlLabel, prog != null || kIsWeb || (saved && downloads.exporting(l.id)) ? null : () async {
                if (saved) { await _confirmDelete(); return; }
                setState(() => dlFailed = false);
                downloads.beginExport(l.id);
                try {
                final ok = await downloads.download(l);
                if (mounted && !ok) setState(() => dlFailed = true);
                if (ok) {
                  /* the clip is on the phone now: an earlier «no connection» note no longer describes it */
                  if (mounted && noNet) setState(() { failed = false; noNet = false; errDetail = ''; });
                  final where = await downloads.export(l);
                  if (mounted && where != null) setState(() => dlPath = where);
                }
                } finally {
                  downloads.endExport(l.id);
                }
              }, prog: prog, danger: saved)),
            ]),
            /* no app copy, but a record of a Download/Scouts copy that could not be verified: its own control, so a
               normal download stays available and the retry does not need one */
            if (!saved && pending) ...[
              const SizedBox(height: 10),
              TextButton.icon(
                onPressed: downloads.exporting(l.id) ? null : () => _confirmDelete(),
                icon: const Icon(Icons.delete_outline_rounded, size: 18, color: Color(0xFFE5484D)),
                label: const Text('جرّب تمسح نسخة Download/Scouts المسجّلة', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: Color(0xFFE5484D))),
              ),
            ],
            const SizedBox(height: 14),
            if (note.isNotEmpty) Text(note, textAlign: TextAlign.center, style: TextStyle(fontSize: 14, height: 1.8, color: t.muted)),
            if (failed && !noNet) ...[
              const SizedBox(height: 10),
              GestureDetector(
                onTap: () => launchUrl(Uri.parse(l.url), mode: LaunchMode.externalApplication),
                child: Container(
                  height: 44, alignment: Alignment.center,
                  decoration: BoxDecoration(borderRadius: BorderRadius.circular(14), border: Border.all(color: t.line, width: 1.5), color: t.dark ? const Color(0x0FFFFFFF) : const Color(0xD9FFFFFF)),
                  child: Text('افتح في مشغل تاني', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: t.navy)),
                ),
              ),
              if (errDetail.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text(errDetail, textDirection: TextDirection.ltr, textAlign: TextAlign.center, style: TextStyle(fontSize: 10.5, color: t.muted))),
            ],
          ]),
        ),
      ]),
    );
  }
}
