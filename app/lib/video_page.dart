import 'dart:io';
import 'dart:ui' show ImageFilter;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:video_player/video_player.dart';
import 'data.dart';
import 'downloads.dart';
import 'site_tokens.dart';
import 'main.dart' show TapScale;

/// site #pg-view for a video: top bar, 16:9 .vmedia, title, chips, play + download buttons, note
class VideoPage extends StatefulWidget {
  final LibItem l;
  const VideoPage(this.l, {super.key});
  @override
  State<VideoPage> createState() => _VideoPageState();
}

class _VideoPageState extends State<VideoPage> {
  VideoPlayerController? v;
  bool failed = false, dlFailed = false;
  String errDetail = '';

  @override
  void initState() {
    super.initState();
    downloads.addListener(_ch);
  }

  void _ch() { if (mounted) setState(() {}); }

  @override
  void dispose() { downloads.removeListener(_ch); v?.dispose(); super.dispose(); }

  Future<void> _start() async {
    if (v != null) { v!.value.isPlaying ? await v!.pause() : await v!.play(); return; }
    final l = widget.l;
    try {
      final p = await downloads.pathOf(l);
      final ctl = p != null ? VideoPlayerController.file(File(p)) : VideoPlayerController.networkUrl(Uri.parse(l.url));
      v = ctl;
      ctl.addListener(() { if (mounted) setState(() {}); });
      setState(() {});
      await ctl.initialize();
      await ctl.play();
      if (mounted) setState(() {});
    } catch (e) {
      final d = '$e'.replaceAll(RegExp(r'https?://\S+'), '').trim();
      if (mounted) setState(() { failed = true; errDetail = d.length > 140 ? d.substring(0, 140) : d; v = null; });
    }
  }

  String _fmt(Duration d) => '${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';

  Widget _chip(SiteTheme t, String s, {bool ok = false}) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 4),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(999),
          color: ok ? (t.dark ? const Color(0x2646C882) : const Color(0x241E8C5A)) : (t.dark ? const Color(0x298B7DFF) : const Color(0x142D2563)),
        ),
        child: Text(s, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, height: 1.5, color: ok ? (t.dark ? const Color(0xFF7EE29A) : const Color(0xFF17724A)) : (t.dark ? const Color(0xFFC9C2FF) : t.navy))),
      );

  Widget _btn(SiteTheme t, String label, VoidCallback? onTap, {bool pri = false, double? prog, bool done = false}) => TapScale(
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
    final prog = downloads.progress[l.id];
    final dlLabel = prog != null ? 'بينزّل… ${(prog * 100).round()}٪' : saved ? '✓ محمّل' : dlFailed ? 'فشل، جرّب تاني' : 'تحميل';
    final note = failed
        ? 'الفيديو مش راضي يشتغل دلوقتي، جرّب تاني بعد شوية.'
        : saved ? 'اتحمّل على موبايلك، تقدر تفتحه من غير نت.' : '"شغّل الآن" بيشغّله مباشرة من النت بدون ما ياخد مساحة. "تحميل" بيحفظه على موبايلك وتفتحه من غير نت.';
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
                aspectRatio: 16 / 9,
                child: Stack(fit: StackFit.expand, children: [
                  const ColoredBox(color: Colors.black),
                  if (l.poster.isNotEmpty && !ready) Image.network(l.poster, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const SizedBox.shrink()),
                  if (ready) Center(child: AspectRatio(aspectRatio: v!.value.aspectRatio, child: VideoPlayer(v!))),
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: l.url.isEmpty ? null : _start,
                    child: Center(
                      child: AnimatedOpacity(
                        duration: const Duration(milliseconds: 200),
                        opacity: playing ? 0 : 1,
                        child: Container(
                          width: 58, height: 58, alignment: Alignment.center,
                          decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xEDFFFFFF), boxShadow: [BoxShadow(color: Color(0x47000000), blurRadius: 18, offset: Offset(0, 8))]),
                          child: v != null && !ready
                              ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2.5, color: Color(0xFF2D2563)))
                              : Icon(Icons.play_arrow_rounded, size: 34, color: t.navy),
                        ),
                      ),
                    ),
                  ),
                  if (ready)
                    Positioned(
                      left: 0, right: 0, bottom: 0,
                      child: Container(
                        padding: const EdgeInsets.fromLTRB(12, 14, 12, 8),
                        decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x00000000), Color(0xAA000000)])),
                        child: Directionality(
                          textDirection: TextDirection.ltr,
                          child: Row(children: [
                            Text(_fmt(v!.value.position), style: const TextStyle(fontSize: 11.5, color: Colors.white, fontWeight: FontWeight.w700)),
                            const SizedBox(width: 8),
                            Expanded(child: VideoProgressIndicator(v!, allowScrubbing: true, padding: const EdgeInsets.symmetric(vertical: 6), colors: const VideoProgressColors(playedColor: Colors.white, bufferedColor: Color(0x66FFFFFF), backgroundColor: Color(0x33FFFFFF)))),
                            const SizedBox(width: 8),
                            Text(_fmt(v!.value.duration), style: const TextStyle(fontSize: 11.5, color: Colors.white, fontWeight: FontWeight.w700)),
                          ]),
                        ),
                      ),
                    ),
                ]),
              ),
            ),
            const SizedBox(height: 16),
            Text(l.title, style: TextStyle(fontSize: 19, height: 1.5, fontWeight: FontWeight.w800, color: t.dark ? const Color(0xFFD9D4FF) : t.navy)),
            const SizedBox(height: 12),
            Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
              _chip(t, 'فيديو'),
              if (l.size.isNotEmpty) _chip(t, l.size),
              if (l.dur.isNotEmpty) _chip(t, l.dur),
              if (saved) _chip(t, 'بدون نت ✓', ok: true),
            ]),
            const SizedBox(height: 14),
            Row(children: [
              Expanded(child: _btn(t, playing ? 'إيقاف الآن' : 'شغّل الآن', l.url.isEmpty ? null : _start, pri: true)),
              const SizedBox(width: 10),
              Expanded(child: _btn(t, dlLabel, prog != null || kIsWeb ? null : () async {
                if (saved) { await downloads.remove(l); return; }
                setState(() => dlFailed = false);
                final ok = await downloads.download(l);
                if (mounted && !ok) setState(() => dlFailed = true);
              }, prog: prog)),
            ]),
            const SizedBox(height: 14),
            Text(note, textAlign: TextAlign.center, style: TextStyle(fontSize: 14, height: 1.8, color: t.muted)),
            if (failed) ...[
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
