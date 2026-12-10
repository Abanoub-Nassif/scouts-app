import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:video_player/video_player.dart';

String fmtDur(Duration d) {
  final h = d.inHours, m = d.inMinutes % 60, s = d.inSeconds % 60;
  final ss = s.toString().padLeft(2, '0');
  return h > 0 ? '$h:${m.toString().padLeft(2, '0')}:$ss' : '${d.inMinutes}:$ss';
}

/// remembered play position per library item
class VidPos {
  static Future<Duration> load(String id) async {
    try { return Duration(milliseconds: (await SharedPreferences.getInstance()).getInt('vpos_$id') ?? 0); } catch (_) { return Duration.zero; }
  }
  static Future<void> save(String id, VideoPlayerController c) async {
    try {
      final v = c.value;
      if (!v.isInitialized) return;
      final p = v.position, d = v.duration;
      final p0 = await SharedPreferences.getInstance();
      // finished or barely started: forget
      if (p.inSeconds < 3 || (d - p).inSeconds < 5) { await p0.remove('vpos_$id'); } else { await p0.setInt('vpos_$id', p.inMilliseconds); }
    } catch (_) {}
  }
}

/// Controls drawn over a VideoPlayer: play/pause, +-10s, drag seek bar, time, speed, mute, fullscreen,
/// double-tap to skip, controls hide by themselves.
class VideoControls extends StatefulWidget {
  final VideoPlayerController c;
  final bool full;
  final VoidCallback onFullscreen;
  final Future<void> Function() onStart;
  /// the clip's length from the document, used when the stream itself reports 0:00
  final Duration? total;
  const VideoControls({super.key, required this.c, required this.full, required this.onFullscreen, required this.onStart, this.total});
  @override
  State<VideoControls> createState() => _VideoControlsState();
}

class _VideoControlsState extends State<VideoControls> {
  bool show = true, muted = false;
  double speed = 1;
  double? drag; // seconds while dragging
  Timer? hide;
  String? flash; // "‎+10" / "-10" feedback
  bool flashRight = true;
  Timer? flashT;

  VideoPlayerController get c => widget.c;

  @override
  void initState() { super.initState(); c.addListener(_l); _arm(); }
  @override
  void dispose() { hide?.cancel(); flashT?.cancel(); c.removeListener(_l); super.dispose(); }
  void _l() { if (!mounted) return; setState(() {}); if (show && c.value.isPlaying && !c.value.isBuffering && drag == null && !(hide?.isActive ?? false)) _arm(); }

  void _arm() {
    hide?.cancel();
    hide = Timer(const Duration(seconds: 2), () { if (mounted && c.value.isPlaying && !c.value.isBuffering && drag == null) setState(() => show = false); });
  }

  void _toggle() { setState(() => show = !show); if (show) _arm(); }

  Future<void> _skip(int s) async {
    final d = c.value.duration, p = c.value.position + Duration(seconds: s);
    await c.seekTo(p < Duration.zero ? Duration.zero : (p > d ? d : p));
    flashT?.cancel();
    setState(() { flash = s > 0 ? '+${s}s' : '${s}s'; flashRight = s > 0; });
    flashT = Timer(const Duration(milliseconds: 650), () { if (mounted) setState(() => flash = null); });
  }

  Future<void> _playPause() async { c.value.isPlaying ? await c.pause() : await c.play(); setState(() => show = true); _arm(); }

  Widget _ib(IconData ic, VoidCallback f, {double size = 26, double box = 44}) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () { f(); _arm(); },
        child: SizedBox(width: box, height: box, child: Icon(ic, size: size, color: Colors.white)),
      );

  @override
  Widget build(BuildContext context) {
    final v = c.value;
    final total = (v.duration > Duration.zero ? v.duration : (widget.total ?? v.duration)).inMilliseconds / 1000.0;
    final pos = drag ?? v.position.inMilliseconds / 1000.0;
    final buf = v.buffered.isEmpty ? 0.0 : v.buffered.last.end.inMilliseconds / 1000.0;
    return Directionality(
      textDirection: TextDirection.ltr,
      child: LayoutBuilder(builder: (ctx, bc) => Stack(fit: StackFit.expand, children: [
        // gestures: single tap toggles controls, double tap on a side skips 10s
        Row(children: [
          Expanded(child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: _toggle, onDoubleTap: () => _skip(-10))),
          Expanded(child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: _toggle, onDoubleTap: () => _skip(10))),
        ]),
        if (flash != null)
          Positioned(
            top: 0, bottom: 0, left: flashRight ? null : 0, right: flashRight ? 0 : null, width: bc.maxWidth * .4,
            child: IgnorePointer(child: Center(child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(color: const Color(0x99000000), borderRadius: BorderRadius.circular(40)),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(flashRight ? Icons.fast_forward_rounded : Icons.fast_rewind_rounded, color: Colors.white, size: 22),
                const SizedBox(width: 6),
                Text(flash!, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 15)),
              ]),
            ))),
          ),
        IgnorePointer(
          ignoring: !show,
          child: AnimatedOpacity(
            duration: const Duration(milliseconds: 180), opacity: show ? 1 : 0,
            child: Stack(fit: StackFit.expand, children: [
              Container(decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x66000000), Color(0x00000000), Color(0x00000000), Color(0xB3000000)], stops: [0, .3, .55, 1]))),
              // centre: back 10 / play / forward 10
              Center(child: Row(mainAxisSize: MainAxisSize.min, children: [
                _ib(Icons.replay_10_rounded, () => _skip(-10), size: 34, box: 56),
                const SizedBox(width: 14),
                GestureDetector(
                  onTap: _playPause,
                  child: Container(width: 62, height: 62, decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0x73000000)),
                      child: (v.isPlaying && v.isBuffering)
                          ? const Center(child: SizedBox(width: 30, height: 30, child: CircularProgressIndicator(strokeWidth: 3, color: Colors.white)))
                          : Icon(v.isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded, size: 40, color: Colors.white)),
                ),
                const SizedBox(width: 14),
                _ib(Icons.forward_10_rounded, () => _skip(10), size: 34, box: 56),
              ])),
              // bottom: seek bar + row
              Positioned(left: 8, right: 8, bottom: 4, child: Column(mainAxisSize: MainAxisSize.min, children: [
                _SeekBar(
                  pos: pos, total: total <= 0 ? 1 : total, buffered: buf,
                  onDrag: (s) { setState(() => drag = s); hide?.cancel(); },
                  onEnd: (s) async { await c.seekTo(Duration(milliseconds: (s * 1000).round())); if (mounted) setState(() => drag = null); _arm(); },
                ),
                Row(children: [
                  const SizedBox(width: 6),
                  Text('${fmtDur(Duration(milliseconds: (pos * 1000).round()))} / ${fmtDur(v.duration > Duration.zero ? v.duration : (widget.total ?? v.duration))}', style: const TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w700)),
                  const Spacer(),
                  PopupMenuButton<double>(
                    tooltip: 'السرعة', color: const Color(0xFF1B1740), initialValue: speed,
                    onSelected: (s) { setState(() => speed = s); c.setPlaybackSpeed(s); _arm(); },
                    itemBuilder: (_) => [for (final s in const [0.5, 0.75, 1.0, 1.25, 1.5, 2.0]) PopupMenuItem(value: s, height: 40, child: Text(s == 1 ? 'عادي' : '${s}x', style: TextStyle(color: s == speed ? const Color(0xFFB9AEFF) : Colors.white, fontWeight: FontWeight.w700)))],
                    child: Container(height: 34, padding: const EdgeInsets.symmetric(horizontal: 10), alignment: Alignment.center,
                        child: Text(speed == 1 ? '1x' : '${speed}x', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 13.5))),
                  ),
                  _ib(muted ? Icons.volume_off_rounded : Icons.volume_up_rounded, () { setState(() => muted = !muted); c.setVolume(muted ? 0 : 1); }, size: 22, box: 40),
                  _ib(widget.full ? Icons.fullscreen_exit_rounded : Icons.fullscreen_rounded, widget.onFullscreen, size: 26, box: 40),
                ]),
              ])),
            ]),
          ),
        ),
      ])),
    );
  }
}

class _SeekBar extends StatelessWidget {
  final double pos, total, buffered;
  final ValueChanged<double> onDrag, onEnd;
  const _SeekBar({required this.pos, required this.total, required this.buffered, required this.onDrag, required this.onEnd});
  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (ctx, bc) {
        final w = bc.maxWidth;
        double at(double dx) => (dx / w).clamp(0.0, 1.0) * total;
        final f = (pos / total).clamp(0.0, 1.0), b = (buffered / total).clamp(0.0, 1.0);
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapUp: (d) => onEnd(at(d.localPosition.dx)),
          onHorizontalDragStart: (d) => onDrag(at(d.localPosition.dx)),
          onHorizontalDragUpdate: (d) => onDrag(at(d.localPosition.dx)),
          onHorizontalDragEnd: (_) => onEnd(pos),
          child: SizedBox(height: 30, child: Stack(alignment: Alignment.centerLeft, children: [
            Container(height: 4, decoration: BoxDecoration(color: const Color(0x40FFFFFF), borderRadius: BorderRadius.circular(9))),
            Container(height: 4, width: w * b, decoration: BoxDecoration(color: const Color(0x66FFFFFF), borderRadius: BorderRadius.circular(9))),
            Container(height: 4, width: w * f, decoration: BoxDecoration(color: const Color(0xFF9A8CFF), borderRadius: BorderRadius.circular(9))),
            Positioned(left: (w * f - 8).clamp(0.0, w - 16), child: Container(width: 16, height: 16, decoration: const BoxDecoration(shape: BoxShape.circle, color: Colors.white, boxShadow: [BoxShadow(color: Color(0x66000000), blurRadius: 6)]))),
          ])),
        );
      });
}

/// fullscreen page: rotates to landscape, same controller keeps playing
class FullscreenVideo extends StatefulWidget {
  final VideoPlayerController c;
  final Future<void> Function() onStart;
  final Duration? total;
  const FullscreenVideo(this.c, this.onStart, {super.key, this.total});
  @override
  State<FullscreenVideo> createState() => _FullscreenVideoState();
}

class _FullscreenVideoState extends State<FullscreenVideo> {
  @override
  void initState() {
    super.initState();
    SystemChrome.setPreferredOrientations([DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight]);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(statusBarIconBrightness: Brightness.light, systemNavigationBarIconBrightness: Brightness.light, statusBarColor: Colors.transparent, systemNavigationBarColor: Colors.transparent));
  }

  @override
  void dispose() {
    SystemChrome.setPreferredOrientations(const []);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.black,
        body: Stack(fit: StackFit.expand, children: [
          Center(child: AspectRatio(aspectRatio: safeAspect(widget.c.value), child: VideoPlayer(widget.c))),
          VideoControls(c: widget.c, full: true, onFullscreen: () => Navigator.of(context).pop(), onStart: widget.onStart, total: widget.total),
        ]),
      );
}

/// The frame a clip is shown in, following the clip's own shape.
///
/// A landscape clip keeps the full width and grows by its ratio. A portrait clip takes the full
/// width too, but its height is capped at 65% of the screen so a tall clip never pushes the rest
/// of the page off screen; when the cap applies the clip is letterboxed, never stretched.
/// the ratio to draw a controller at. A stream that has not reported its size yet answers
/// size 0x0, and 0/0 is NaN: an AspectRatio of NaN lays out to nothing, which is a black frame
/// with the sound playing. Anything that is not a real ratio falls back.
double safeAspect(VideoPlayerValue v, {double fallback = 16 / 9}) {
  final s = v.size;
  /* video_player answers 1.0 for an empty size, which reads as a real 1:1 clip, so the size is
     checked first: an empty one means the picture has not arrived */
  if (s.width <= 0 || s.height <= 0) return fallback;
  final ar = s.width / s.height;
  return (ar.isFinite && ar > 0.05) ? ar : fallback;
}

class VideoFrame extends StatelessWidget {
  final double? aspect;
  final double fallback;
  final double radius;
  /// what the frame shows wherever the media does not reach: black, never the page behind it
  final Color color;
  final Widget child;
  const VideoFrame({super.key, required this.aspect, required this.child, this.fallback = 16 / 9, this.radius = 0, this.color = Colors.black});

  @override
  Widget build(BuildContext context) {
    final raw = aspect;
    final ar = (raw != null && raw.isFinite && raw > 0.05) ? raw : fallback;
    final maxH = MediaQuery.of(context).size.height * 0.65;
    return LayoutBuilder(builder: (ctx, bc) {
      final w = bc.maxWidth;
      final natural = w / ar;
      final h = natural > maxH ? maxH : natural;
      final box = ColoredBox(
        color: color,
        child: Center(child: AspectRatio(aspectRatio: ar, child: child)),
      );
      return SizedBox(
        width: w,
        height: h,
        child: radius > 0 ? ClipRRect(borderRadius: BorderRadius.circular(radius), child: box) : box,
      );
    });
  }
}
