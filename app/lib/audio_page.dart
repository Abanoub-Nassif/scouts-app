import 'dart:async';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'downloads.dart';
import 'dart:math' as math;
import 'dart:ui' show ImageFilter, FontFeature;
import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'data.dart';
import 'main.dart' show TapScale;
import 'site_tokens.dart';

String _fmt(Duration d) {
  final s = d.inSeconds;
  final h = s ~/ 3600, m = (s % 3600) ~/ 60, x = s % 60;
  final xx = x.toString().padLeft(2, '0');
  return h > 0 ? '$h:${m.toString().padLeft(2, '0')}:$xx' : '$m:$xx';
}

/// The site's audio view (#pg-view for audio): top bar, the big .apl player (wave seek, play/pause, -10/+10, speed), title and chips.
class AudioPage extends StatefulWidget {
  final LibItem l;
  final String stageName;
  const AudioPage(this.l, this.stageName, {super.key});
  @override
  State<AudioPage> createState() => _AudioPageState();
}

class _AudioPageState extends State<AudioPage> {
  final player = AudioPlayer();
  static const speeds = [1.0, 1.25, 1.5, 2.0];
  int si = 0;
  Duration pos = Duration.zero, dur = Duration.zero;
  bool playing = false, loading = true, failed = false, dragging = false;
  double dragP = 0;
  final subs = <StreamSubscription>[];

  @override
  void initState() {
    super.initState();
    subs.add(player.positionStream.listen((p) { if (mounted && !dragging) setState(() => pos = p); }));
    subs.add(player.durationStream.listen((d) { if (mounted && d != null) setState(() => dur = d); }));
    subs.add(player.playerStateStream.listen((s) {
      if (!mounted) return;
      if (s.processingState == ProcessingState.completed) { player.pause(); player.seek(Duration.zero); }
      setState(() { playing = s.playing && s.processingState != ProcessingState.completed; loading = s.processingState == ProcessingState.loading || s.processingState == ProcessingState.buffering; });
    }));
    downloads.addListener(_dl);
    _load();
  }

  bool dlFailed = false;
  /// where the phone's own copy landed after a download
  String dlPath = '';
  void _dl() { if (mounted) setState(() {}); }

  Future<void> _load() async {
    try {
      if (widget.l.url.isEmpty) throw 'no url';
      final lp = await downloads.pathOf(widget.l);
      if (lp != null) { await player.setFilePath(lp); } else { await player.setUrl(widget.l.url, preload: true); }
      if (mounted) setState(() => failed = false);
    } catch (e) {
      debugPrint('AUDIO load error: $e');
      if (mounted) setState(() { failed = true; loading = false; });
    }
  }

  @override
  void dispose() { downloads.removeListener(_dl); for (final s in subs) { s.cancel(); } player.dispose(); super.dispose(); }

  double get progress {
    if (dur.inMilliseconds <= 0) return 0;
    return dragging ? dragP : (pos.inMilliseconds / dur.inMilliseconds).clamp(0.0, 1.0);
  }

  void _seekTo(double p) { if (dur.inMilliseconds > 0) player.seek(Duration(milliseconds: (p.clamp(0.0, 1.0) * dur.inMilliseconds).round())); }
  void _skip(int sec) { final t = pos + Duration(seconds: sec); player.seek(t < Duration.zero ? Duration.zero : (t > dur && dur > Duration.zero ? dur : t)); }
  void _toggle() { if (failed) { setState(() { failed = false; loading = true; }); _load(); return; } if (playing) { player.pause(); } else { player.play().catchError((e) { debugPrint('AUDIO play error: $e'); }); } }

  @override
  Widget build(BuildContext c) {
    final t = Site.of(c);
    final l = widget.l;
    final p = progress;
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
                        decoration: BoxDecoration(shape: BoxShape.circle, color: t.dark ? const Color(0x12FFFFFF) : const Color(0xBFFFFFFF), border: Border.all(color: t.dark ? const Color(0x1AFFFFFF) : const Color(0x1F2D2563))),
                        child: Icon(Icons.arrow_forward, size: 20, color: t.dark ? const Color(0xFFD4CFFF) : t.navy),
                      ),
                    ),
                    Expanded(child: Center(child: Text('صوت', style: TextStyle(fontSize: 21, fontWeight: FontWeight.w800, color: t.heading)))),
                    const SizedBox(width: 40),
                  ]),
                ),
              ),
            ),
          ),
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(M.padX, 24, M.padX, 40),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              _card(t, l, p),
              const SizedBox(height: 14),
              if (prettyLibTitle(l).isNotEmpty) Text(prettyLibTitle(l), style: TextStyle(fontSize: 19, height: 1.5, fontWeight: FontWeight.w800, color: t.heading)),
              const SizedBox(height: 14),
              Wrap(spacing: 8, runSpacing: 8, children: [
                _chip(t, 'صوت'),
                if (l.size.isNotEmpty) _chip(t, '\u2066${l.size}\u2069'),
                if (l.dur.isNotEmpty) _chip(t, l.dur),
                if (widget.stageName.isNotEmpty) _chip(t, widget.stageName),
                if (downloads.has(l.id)) _chip(t, 'بدون نت', icon: Icons.offline_pin_rounded),
              ]),
              const SizedBox(height: 14),
              _dlBtn(t, l),
              if (dlPath.isNotEmpty) Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Text('اتحفظ في التنزيلات · $dlPath', textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12.5, height: 1.7, fontWeight: FontWeight.w700, color: t.dark ? const Color(0xFF7EE29A) : const Color(0xFF17724A))),
              ),
              if (failed) Padding(padding: const EdgeInsets.only(top: 14), child: Text('الملف مش متاح دلوقتي، جرّب تاني بعد شوية.', style: TextStyle(fontSize: 13.5, color: t.muted, height: 1.7))),
            ]),
          ),
        ),
      ]),
    );
  }

  Widget _dlBtn(SiteTheme t, LibItem l) {
    final prog = downloads.progress[l.id];
    final saved = downloads.has(l.id);
    final label = prog != null ? 'بينزّل… ${(prog * 100).round()}٪' : saved ? 'محمّل (اضغط للمسح)' : dlFailed ? 'فشل، جرّب تاني' : 'تحميل';
    return TapScale(
      scale: .965,
      onTap: prog != null || kIsWeb || l.url.isEmpty ? null : () async {
        if (saved) { await downloads.remove(l); return; }
        setState(() => dlFailed = false);
        final ok = await downloads.download(l);
        if (mounted && !ok) setState(() => dlFailed = true);
        if (ok) {
          final where = await downloads.export(l);
          if (mounted && where != null) setState(() => dlPath = where);
        }
      },
      child: Container(
        height: 52, width: double.infinity, alignment: Alignment.center, clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(18), color: t.dark ? const Color(0x12FFFFFF) : const Color(0xE6FFFFFF), border: Border.all(color: t.line, width: 1.5)),
        child: Stack(alignment: Alignment.center, children: [
          if (prog != null) Positioned.fill(child: Align(alignment: AlignmentDirectional.centerStart, child: FractionallySizedBox(widthFactor: prog.clamp(0.0, 1.0), child: Container(color: const Color(0x294A3D99))))),
          Text(label, style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: t.dark ? const Color(0xFFD4CFFF) : t.navy)),
        ]),
      ),
    );
  }

  Widget _chip(SiteTheme t, String s, {IconData? icon}) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 4),
        decoration: BoxDecoration(color: t.dark ? const Color(0x298B7DFF) : const Color(0x142D2563), borderRadius: BorderRadius.circular(999)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (icon != null) ...[Icon(icon, size: 14, color: t.dark ? const Color(0xFFC9C2FF) : t.navy), const SizedBox(width: 4)],
          Text(s, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: t.dark ? const Color(0xFFC9C2FF) : t.navy, height: 1.5)),
        ]),
      );

  Widget _card(SiteTheme t, LibItem l, double p) {
    const white = Colors.white;
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        gradient: LinearGradient(begin: const Alignment(-0.42, -0.91), end: const Alignment(0.42, 0.91), stops: const [0, .72], colors: t.dark ? const [Color(0xFF2A2160), Color(0xFF120F2B)] : const [Color(0xFF4A3D99), Color(0xFF2D2563)]),
        boxShadow: t.dark ? const [BoxShadow(color: Color(0x8C000000), blurRadius: 36, offset: Offset(0, 16))] : const [BoxShadow(color: Color(0x472D2563), blurRadius: 32, offset: Offset(0, 16))],
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(children: [
        Positioned(top: -60, left: -50, child: Container(width: 170, height: 170, decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0x38C9A24A)))),
        if (t.dark) Positioned(top: 0, left: 0, right: 0, child: Container(height: 1, color: const Color(0x1AFFFFFF))),
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 22, 18, 18),
          child: Column(children: [
            Row(children: [
              Container(width: 46, height: 46, decoration: BoxDecoration(color: const Color(0x24FFFFFF), borderRadius: BorderRadius.circular(14)), child: const Icon(Icons.music_note_rounded, size: 22, color: white)),
              const SizedBox(width: 12),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                if (prettyLibTitle(l).isNotEmpty) Text(prettyLibTitle(l), maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: white, height: 1.4)),
                Text('صوت${l.size.isEmpty ? '' : ' · \u2066${l.size}\u2069'}', style: const TextStyle(fontSize: 11, color: Color(0xB3FFFFFF), height: 1.6)),
              ])),
              const SizedBox(width: 62),
            ]),
            const SizedBox(height: 14),
            _wave(p),
            const SizedBox(height: 8),
            Directionality(
              textDirection: TextDirection.ltr,
              child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                Text(_fmt(dragging ? Duration(milliseconds: (dragP * dur.inMilliseconds).round()) : pos), style: _tm),
                Text(dur > Duration.zero ? _fmt(dur) : (l.dur.isEmpty ? '0:00' : l.dur), style: _tm),
              ]),
            ),
            const SizedBox(height: 14),
            Directionality(
              textDirection: TextDirection.ltr,
              child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                _sk('-10', () => _skip(-10)),
                const SizedBox(width: 16),
                TapScale(
                  scale: .92,
                  onTap: _toggle,
                  child: Container(
                    width: 64, height: 64, alignment: Alignment.center,
                    decoration: const BoxDecoration(shape: BoxShape.circle, color: white, boxShadow: [BoxShadow(color: Color(0x4D000000), blurRadius: 22, offset: Offset(0, 10))]),
                    child: loading && !failed
                        ? SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2.4, color: t.navy))
                        : Icon(playing ? Icons.pause_rounded : Icons.play_arrow_rounded, size: 34, color: t.navy),
                  ),
                ),
                const SizedBox(width: 16),
                _sk('+10', () => _skip(10)),
              ]),
            ),
          ]),
        ),
        // speed pill, top at the end side
        Positioned(
          top: 18, left: 16,
          child: TapScale(
            scale: .94,
            onTap: () { setState(() => si = (si + 1) % speeds.length); player.setSpeed(speeds[si]); },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
              decoration: BoxDecoration(color: const Color(0x29FFFFFF), borderRadius: BorderRadius.circular(999)),
              child: Text('${speeds[si] == speeds[si].roundToDouble() ? speeds[si].toInt() : speeds[si]}x', style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: white, height: 1.5)),
            ),
          ),
        ),
      ]),
    );
  }

  static const _tm = TextStyle(fontSize: 11.5, height: 1.9, fontWeight: FontWeight.w700, color: Color(0xD9FFFFFF), fontFeatures: [FontFeature.tabularFigures()]);

  Widget _sk(String s, VoidCallback f) => TapScale(
        scale: .9,
        onTap: f,
        child: Container(width: 46, height: 46, alignment: Alignment.center, decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0x24FFFFFF)), child: Text(s, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: Colors.white))),
      );

  Widget _wave(double p) {
    const n = 44;
    return Directionality(
      textDirection: TextDirection.ltr,
      child: LayoutBuilder(builder: (c, bc) {
        final w = bc.maxWidth;
        double at(Offset o) => (o.dx / w).clamp(0.0, 1.0);
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapUp: (d) => _seekTo(at(d.localPosition)),
          onHorizontalDragStart: (d) => setState(() { dragging = true; dragP = at(d.localPosition); }),
          onHorizontalDragUpdate: (d) => setState(() => dragP = at(d.localPosition)),
          onHorizontalDragEnd: (_) { _seekTo(dragP); setState(() { dragging = false; pos = Duration(milliseconds: (dragP * dur.inMilliseconds).round()); }); },
          onHorizontalDragCancel: () => setState(() => dragging = false),
          child: SizedBox(
            height: 62,
            child: Stack(clipBehavior: Clip.none, children: [
              Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
                for (var i = 0; i < n; i++) ...[
                  if (i > 0) const SizedBox(width: 3),
                  Expanded(child: Center(child: Container(height: (14 + ((math.sin(i * 1.7) * math.cos(i * .45)).abs() * 46).round()).toDouble(), decoration: BoxDecoration(color: i < (p * n).round() ? Colors.white : const Color(0x42FFFFFF), borderRadius: BorderRadius.circular(3))))),
                ],
              ]),
              Positioned(
                left: p * w - 7.5, top: 31 - 7.5,
                child: Transform.scale(
                  scale: dragging ? 1.25 : 1,
                  child: Container(width: 15, height: 15, decoration: const BoxDecoration(shape: BoxShape.circle, color: Colors.white, boxShadow: [BoxShadow(color: Color(0x59000000), blurRadius: 8, offset: Offset(0, 2)), BoxShadow(color: Color(0x2EFFFFFF), spreadRadius: 4)])),
                ),
              ),
            ]),
          ),
        );
      }),
    );
  }
}
