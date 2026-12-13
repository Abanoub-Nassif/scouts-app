import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart' show XFile;
import 'package:just_audio/just_audio.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
import 'package:video_player/video_player.dart';
import 'mp4info.dart';
import 'photo.dart' show pickLibFile;
import 'tmp.dart';
import 'site_tokens.dart';
import 'video_controls.dart';

/// the mic, behind a small interface so the widget tests can drive the three
/// states (idle / recording / done) without a device
abstract class RecEngine {
  Future<bool> start(String path);
  Future<String?> stop();
  Future<void> dispose();
}

class MicEngine implements RecEngine {
  final _r = AudioRecorder();
  @override
  Future<bool> start(String path) async {
    if (!await _r.hasPermission()) return false;
    await _r.start(const RecordConfig(encoder: AudioEncoder.aacLc, bitRate: 128000, sampleRate: 44100), path: path);
    return true;
  }

  @override
  Future<String?> stop() => _r.stop();

  @override
  Future<void> dispose() async => _r.dispose();
}

/// camera capture for the video dialog; injectable for the same reason as [RecEngine]
typedef CamPick = Future<XFile?> Function();

String mmss(int s) => '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';

Future<Directory> _tmpDir() async {
  try {
    final d = Directory.systemTemp; // flutter points TMPDIR at the app cache on Android
    if (d.existsSync()) return d;
  } catch (_) {}
  try {
    return await getTemporaryDirectory();
  } catch (_) {
    return Directory.systemTemp;
  }
}

int _sizeOf(String path) {
  try {
    final f = File(path);
    return f.existsSync() ? f.lengthSync() : 0;
  } catch (_) {
    return 0;
  }
}

/// the big round action the two dialogs are built around
class RoundBtn extends StatelessWidget {
  const RoundBtn({super.key, required this.icon, this.onTap, this.color, this.size = 68, this.tooltip});

  final IconData icon;
  final VoidCallback? onTap;
  final Color? color;
  final double size;
  final String? tooltip;

  @override
  Widget build(BuildContext c) {
    final t = Site.of(c);
    final bg = color ?? (t.dark ? const Color(0xFF6B5BE0) : const Color(0xFF2D2563));
    final b = Material(
      color: bg,
      shape: const CircleBorder(),
      elevation: 2,
      shadowColor: const Color(0x40000000),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: SizedBox(width: size, height: size, child: Icon(icon, size: size * .44, color: Colors.white)),
      ),
    );
    return tooltip == null ? b : Tooltip(message: tooltip!, child: b);
  }
}

/// the control that sits beside the round button: same height as the circle,
/// a filled surface instead of a hairline, readable in both themes
class SideBtn extends StatelessWidget {
  const SideBtn({super.key, required this.icon, required this.label, this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext c) {
    final t = Site.of(c);
    final fg = onTap == null ? t.muted : (t.dark ? const Color(0xFFE6E2FF) : const Color(0xFF2D2563));
    return Material(
      color: t.dark ? const Color(0x24FFFFFF) : const Color(0x142D2563),
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          height: 54,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: t.dark ? const Color(0x2EFFFFFF) : const Color(0x1F2D2563)),
          ),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(icon, size: 20, color: fg),
            const SizedBox(width: 8),
            Flexible(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: fg))),
          ]),
        ),
      ),
    );
  }
}

/// the compact circle the bars use for their one action
Widget miniBtn({required IconData icon, required Color color, required VoidCallback onTap, String? tooltip}) {
  final b = Material(
    color: color,
    shape: const CircleBorder(),
    clipBehavior: Clip.antiAlias,
    child: InkWell(onTap: onTap, customBorder: const CircleBorder(), child: SizedBox(width: 44, height: 44, child: Icon(icon, size: 20, color: Colors.white))),
  );
  return tooltip == null ? b : Tooltip(message: tooltip, child: b);
}

/// the row the recorder and the camera share: one 68 tall bar, the one action as
/// a compact circle inside it, the second verb as a text button beside it. the
/// height is the same in every state, so the dialog never moves
Widget mediaBar({
  required SiteTheme t,
  Widget? lead,
  Widget? middle,
  Widget? trailing,
  Widget? primary,
  required String actionLabel,
  required VoidCallback onAction,
  bool live = false,
}) {
  return SizedBox(
    height: 68,
    child: Row(children: [
      Expanded(
        child: Container(
          height: 68,
          padding: const EdgeInsetsDirectional.only(start: 14, end: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            color: t.dark ? const Color(0x1FFFFFFF) : const Color(0x0D2D2563),
            border: Border.all(
              color: live
                  ? (t.dark ? const Color(0x3DFF6B6B) : const Color(0x22C0392B))
                  : (t.dark ? const Color(0x2EFFFFFF) : const Color(0x1F2D2563)),
            ),
          ),
          child: Row(children: [
            if (lead != null) ...[lead, const SizedBox(width: 10)],
            if (middle == null) const Spacer() else Expanded(child: middle),
            if (trailing != null) ...[const SizedBox(width: 6), trailing],
            if (primary != null) ...[const SizedBox(width: 8), primary],
          ]),
        ),
      ),
      const SizedBox(width: 4),
      TextButton(
        onPressed: onAction,
        style: TextButton.styleFrom(minimumSize: const Size(0, 44), padding: const EdgeInsets.symmetric(horizontal: 8)),
        child: Text(actionLabel, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
      ),
    ]),
  );
}

/// the progress line the player draws on the media: drag or tap to seek
class PlayerScrub extends StatelessWidget {
  const PlayerScrub({super.key, required this.frac, required this.time, required this.onSeek, this.onMedia = true});

  final double frac;
  final String time;
  final void Function(double) onSeek;
  final bool onMedia;

  @override
  Widget build(BuildContext c) {
    final t = Site.of(c);
    final fg = onMedia ? Colors.white : t.heading;
    final bg = onMedia ? const Color(0x4DFFFFFF) : (t.dark ? const Color(0x33FFFFFF) : const Color(0x1F2D2563));
    final rtl = Directionality.of(c) == TextDirection.rtl;
    return LayoutBuilder(builder: (c2, box) {
      void seekAt(double dx) {
        final f = (dx / box.maxWidth).clamp(0.0, 1.0);
        onSeek(rtl ? 1 - f : f);
      }

      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (d) => seekAt(d.localPosition.dx),
        onHorizontalDragUpdate: (d) => seekAt(d.localPosition.dx),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Stack(alignment: AlignmentDirectional.centerStart, children: [
            Container(height: 3, decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(2))),
            FractionallySizedBox(
              widthFactor: frac.clamp(0.0, 1.0),
              alignment: AlignmentDirectional.centerStart,
              child: Container(height: 3, decoration: BoxDecoration(color: fg, borderRadius: BorderRadius.circular(2))),
            ),
          ]),
          const SizedBox(height: 6),
          Row(children: [Text('\u2066$time\u2069', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: onMedia ? Colors.white.withAlpha(235) : t.muted))]),
        ]),
      );
    });
  }
}

/// a small control sitting on the media itself
Widget onMediaBtn({required IconData icon, required VoidCallback onTap, String? tooltip, bool pill = false, String? label}) {
  final child = Container(
    height: pill ? 30 : 32,
    width: pill ? null : 32,
    padding: EdgeInsets.symmetric(horizontal: pill ? 10 : 0),
    decoration: BoxDecoration(
      color: const Color(0x8C000000),
      shape: pill ? BoxShape.rectangle : BoxShape.circle,
      borderRadius: pill ? BorderRadius.circular(99) : null,
    ),
    child: Row(mainAxisSize: MainAxisSize.min, children: [
      Icon(icon, size: pill ? 14 : 17, color: Colors.white),
      if (label != null) ...[const SizedBox(width: 5), Text(label, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Colors.white))],
    ]),
  );
  final b = GestureDetector(onTap: onTap, child: child);
  return tooltip == null ? b : Tooltip(message: tooltip, child: b);
}

/// the site's recorder: round «سجّل بالمايك» / live timer / «اسمعه قبل ما تحفظ»
class RecBox extends StatefulWidget {
  const RecBox({super.key, this.engine, this.next, required this.onRecorded, this.onCleared});

  final RecEngine? engine;

  /// the «ارفع ملف من الموبايل» control that sits beside the round button
  final Widget? next;
  final void Function(String path, String name, int bytes, int seconds) onRecorded;
  final VoidCallback? onCleared;

  @override
  State<RecBox> createState() => _RecBoxState();
}

class _RecBoxState extends State<RecBox> with SingleTickerProviderStateMixin {
  late final RecEngine _eng = widget.engine ?? MicEngine();
  late final AnimationController _pulse;

  @override
  void initState() {
    super.initState();
    _pulse = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100));
  }
  AudioPlayer? _player;
  String _loadedPath = '';
  String _state = 'idle', _path = '', _name = 'تسجيل.m4a';
  int _sec = 0, _bytes = 0;
  bool _playing = false;
  Timer? _tm, _tick;
  Duration _pos = Duration.zero, _total = Duration.zero;

  @override
  void dispose() {
    _tm?.cancel();
    _tick?.cancel();
    _pulse.dispose();
    _player?.dispose();
    _eng.dispose();
    super.dispose();
  }

  /// drops the player with the sound: a cancel, a re-record or a new take must
  /// never leave the previous recording playing in the speaker
  Future<void> _dropPlayer() async {
    final pl = _player;
    _player = null;
    _loadedPath = '';
    if (pl == null) return;
    try {
      await pl.stop();
    } catch (_) {}
    try {
      await pl.dispose();
    } catch (_) {}
  }

  void _pulseTo(bool on) {
    if (on) {
      if (!_pulse.isAnimating) _pulse.repeat(reverse: true);
    } else if (_pulse.isAnimating) {
      _pulse.stop();
      _pulse.value = 0;
    }
  }

  void _say(String m) {
    if (!mounted) return;
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content: Text(m), duration: const Duration(seconds: 3)));
  }

  Future<void> _start() async {
    final dir = await _tmpDir();
    final path = '${dir.path}/تسجيل-${DateTime.now().millisecondsSinceEpoch}.m4a';
    bool ok;
    try {
      ok = await _eng.start(path);
    } catch (_) {
      _say('مش قادر أفتح المايك');
      return;
    }
    if (!ok) {
      _say('المايك مرفوض، اسمح للتطبيق بالميكروفون أو ارفع ملف');
      return;
    }
    if (!mounted) return;
    _tm?.cancel();
    _tick?.cancel();
    await _dropPlayer();
    if (!mounted) return;
    setState(() {
      _state = 'live';
      _sec = 0;
      _path = path;
      _name = 'تسجيل.m4a';
      _bytes = 0;
      _playing = false;
    });
    _pulseTo(true);
    _tm = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _sec++);
    });
  }

  Future<void> _stop() async {
    _tm?.cancel();
    _tick?.cancel();
    _pulseTo(false);
    String? p;
    try {
      p = await _eng.stop();
    } catch (_) {
      p = null;
    }
    final path = p ?? _path;
    if (!mounted) return;
    setState(() {
      _state = 'done';
      _path = path;
      _bytes = _sizeOf(path);
      _playing = false;
      _pos = Duration.zero;
      _total = Duration(seconds: _sec);
    });
    widget.onRecorded(path, _name, _bytes, _sec);
  }

  Future<void> _cancel() async {
    _tm?.cancel();
    _tick?.cancel();
    _pulseTo(false);
    try {
      await _eng.stop();
    } catch (_) {}
    await _dropPlayer();
    if (!mounted) return;
    dropTemp(_path);
    setState(() {
      _state = 'idle';
      _sec = 0;
      _path = '';
      _bytes = 0;
      _playing = false;
      _pos = Duration.zero;
      _total = Duration.zero;
    });
    widget.onCleared?.call();
  }

  Future<void> _again() async {
    await _cancel();
    await _start();
  }

  Future<void> _seekTo(double f) async {
    final pl = _player;
    if (pl == null) return;
    final d = pl.duration ?? _total;
    if (d.inMilliseconds <= 0) return;
    final target = Duration(milliseconds: (d.inMilliseconds * f).round());
    try {
      await pl.seek(target);
      if (mounted) setState(() => _pos = target);
    } catch (_) {}
  }

  Future<void> _toggle() async {
    if (_path.isEmpty) return;
    try {
      final pl = _player ??= AudioPlayer();
      if (pl.playing) {
        await pl.pause();
        _tick?.cancel();
        if (mounted) setState(() => _playing = false);
        return;
      }
      if (_loadedPath != _path || pl.duration == null || pl.processingState == ProcessingState.idle) {
        await pl.setFilePath(_path);
        _loadedPath = _path;
      }
      await pl.seek(Duration.zero);
      pl.play();
      if (mounted) setState(() => _playing = true);
      _tick?.cancel();
      _tick = Timer.periodic(const Duration(milliseconds: 250), (_) {
        if (!mounted) return;
        final p = _player?.position ?? Duration.zero;
        final d = _player?.duration ?? Duration.zero;
        setState(() {
          _pos = p;
          if (d.inMilliseconds > 0) _total = d;
          if (_player != null && !_player!.playing) _playing = false;
        });
        if (_player == null || !_player!.playing) _tick?.cancel();
      });
    } catch (_) {
      _say('مش قادر يشغّل التسجيل هنا');
    }
  }

  /// the recording state: one bar, pulsing dot, timer, level meter, stop inside
  Widget _liveBar(SiteTheme t) {
    const red = Color(0xFFC0392B);
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: mediaBar(
        t: t,
        live: true,
        lead: Row(mainAxisSize: MainAxisSize.min, children: [
          AnimatedBuilder(
            animation: _pulse,
            builder: (_, __) => Container(width: 10, height: 10, decoration: BoxDecoration(shape: BoxShape.circle, color: red.withAlpha((110 + 145 * _pulse.value).round()))),
          ),
          const SizedBox(width: 10),
          Text(mmss(_sec), style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: t.heading)),
        ]),
        middle: _meter(red),
        primary: miniBtn(icon: Icons.stop_rounded, color: red, onTap: _stop, tooltip: 'إيقاف التسجيل'),
        actionLabel: 'إلغاء',
        onAction: _cancel,
      ),
    );
  }

  Widget _meter(Color red) => AnimatedBuilder(
        animation: _pulse,
        builder: (_, __) => Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (var i = 0; i < 12; i++)
              Container(
                width: 3,
                height: 6 + 22 * (((i * 7 + (_pulse.value * 26).round()) % 13) / 12),
                margin: const EdgeInsets.symmetric(horizontal: 1.5),
                decoration: BoxDecoration(color: red.withAlpha(160), borderRadius: BorderRadius.circular(2)),
              ),
          ],
        ),
      );

  @override
  Widget build(BuildContext c) {
    final t = Site.of(c);
    if (_state == 'live') {
      return _liveBar(t);
    }
    if (_state == 'done') {
      final total = _total.inMilliseconds > 0 ? _total.inMilliseconds : _sec * 1000;
      final frac = total <= 0 ? 0.0 : (_pos.inMilliseconds / total).clamp(0.0, 1.0);
      return Padding(
        padding: const EdgeInsets.only(top: 8),
        child: SizedBox(
          height: 68,
          child: Container(
            padding: const EdgeInsetsDirectional.only(start: 10, end: 6),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              color: t.dark ? const Color(0x1FFFFFFF) : const Color(0x0D2D2563),
              border: Border.all(color: t.dark ? const Color(0x2EFFFFFF) : const Color(0x1F2D2563)),
            ),
            child: Row(children: [
              miniBtn(icon: _playing ? Icons.pause_rounded : Icons.play_arrow_rounded, color: t.dark ? const Color(0xFF6B5BE0) : const Color(0xFF2D2563), onTap: _toggle, tooltip: 'اسمع التسجيل'),
              const SizedBox(width: 10),
              Expanded(child: PlayerScrub(frac: frac, time: '${mmss(_pos.inSeconds)} / ${mmss((total / 1000).round())}', onSeek: _seekTo, onMedia: false)),
              const SizedBox(width: 4),
              IconButton(onPressed: _again, icon: Icon(Icons.refresh_rounded, size: 20, color: t.heading), tooltip: 'إعادة التسجيل'),
              IconButton(onPressed: _cancel, icon: const Icon(Icons.delete_outline_rounded, size: 20, color: Color(0xFFC0392B)), tooltip: 'حذف التسجيل'),
            ]),
          ),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(children: [
        RoundBtn(icon: Icons.mic_none_rounded, size: 68, onTap: _start, tooltip: 'سجّل بالمايك'),
        const SizedBox(width: 14),
        Expanded(child: widget.next ?? const SizedBox.shrink()),
      ]),
    );
  }
}

/// round file button beside the upload control, clip previewed before saving
class CapBox extends StatefulWidget {
  const CapBox({super.key, this.picker, this.next, required this.onCaptured, this.onCleared});

  final CamPick? picker;
  final Widget? next;
  final void Function(String path, String name, int bytes, int ms) onCaptured;
  final VoidCallback? onCleared;

  @override
  State<CapBox> createState() => _CapBoxState();
}

class _CapBoxState extends State<CapBox> {
  String _path = '', _name = '';
  int _bytes = 0, _ms = 0;
  VideoPlayerController? _v;
  bool _playing = false;
  /// what the clip's own headers say about its two tracks: the measurement the camera is judged on
  ClipDurations? _durs;
  /// the size the clip is drawn at, from its own tkhd and matrix. Some devices have the player
  /// report the frame as encoded, which drew a portrait clip inside a landscape box.
  int _vw = 0, _vh = 0;

  @override
  void dispose() {
    _v?.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    /* a clip is a file, the way the site takes it: the picker opens the phone's files and the
       member chooses an existing video. The app has no camera of its own */
    final pick = widget.picker ??
        () async {
          final f = await pickLibFile('video');
          if (f == null || f.path == null) return null;
          return XFile(f.path!, name: f.name);
        };
    XFile? f;
    try {
      f = await pick();
    } catch (_) {
      if (mounted) ScaffoldMessenger.maybeOf(context)?.showSnackBar(const SnackBar(content: Text('مش قادر أفتح ملفات الفيديو')));
      return;
    }
    if (f == null || f.path.isEmpty) return;
    /* the clip this one replaces is on its way out of the form: its temporary file goes too */
    if (_path.isNotEmpty && _path != f.path) dropTemp(_path);
    final bytes = _sizeOf(f.path);
    final name = f.name.isEmpty ? 'فيديو.mp4' : f.name;
    await _v?.dispose();
    _v = null;
    if (!mounted) return;
    final hdr = clipDurations(f.path);
    if (!mounted) return;
    setState(() {
      _path = f!.path;
      _name = name;
      _bytes = bytes;
      _ms = 0;
      _playing = false;
      _durs = hdr;
      _vw = hdr?.videoW ?? 0;
      _vh = hdr?.videoH ?? 0;
    });
    final c = VideoPlayerController.file(File(f.path));
    try {
      await c.initialize();
      await c.setVolume(0);
      await c.seekTo(Duration.zero);
      if (!mounted) {
        await c.dispose();
        return;
      }
      c.addListener(() {
        if (!mounted) return;
        if (_playing != c.value.isPlaying) setState(() => _playing = c.value.isPlaying);
      });
      setState(() {
        _v = c;
        _ms = c.value.duration.inMilliseconds;
      });
    } catch (_) {
      await c.dispose();
    }
    widget.onCaptured(_path, _name, _bytes, _ms);
  }

  /// «الفيديو 0:07 • الصوت 0:07»: the numbers Bebo needs to see, in red when the sound stops first
  String _durLine(ClipDurations d) {
    final v = mmss((d.videoMs / 1000).round());
    final a = d.hasAudio ? mmss((d.audioMs / 1000).round()) : 'مفيش صوت';
    /* the turn belongs to the measurement: it decides whether the frame comes out the right way */
    final r = d.rotationDeg == 0 ? '' : ' • دوران ${d.rotationDeg}°';
    return d.audioShort ? 'الفيديو $v • الصوت $a$r — الصوت ناقص' : 'الفيديو $v • الصوت $a$r';
  }

  void _clear() {
    _v?.dispose();
    dropTemp(_path);
    setState(() {
      _v = null;
      _path = '';
      _name = '';
      _bytes = 0;
      _ms = 0;
      _playing = false;
      _durs = null;
      _vw = 0;
      _vh = 0;
    });
    widget.onCleared?.call();
  }

  Future<void> _seekTo(double f) async {
    final c = _v;
    if (c == null || !c.value.isInitialized) return;
    final total = c.value.duration.inMilliseconds;
    if (total <= 0) return;
    try {
      await c.seekTo(Duration(milliseconds: (total * f).round()));
    } catch (_) {}
  }

  Future<void> _toggle() async {
    final c = _v;
    if (c == null) return;
    if (c.value.isPlaying) {
      await c.pause();
      setState(() => _playing = false);
    } else {
      await c.setVolume(1);
      await c.play();
      setState(() => _playing = true);
    }
  }

  @override
  Widget build(BuildContext c) {
    final t = Site.of(c);
    if (_path.isEmpty) {
      return Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Row(children: [
          /* one control: the square. It takes the same local pick the round button did, so the
             preview, the length and the shape checks stay, and the upload happens on save */
          Expanded(child: SideBtn(icon: Icons.upload_file, label: 'ارفع ملف من الموبايل', onTap: _pick)),
        ]),
      );
    }
    final ready = _v != null && _v!.value.isInitialized;
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        VideoFrame(
          aspect: _vw > 0 && _vh > 0 ? _vw / _vh : (ready ? safeAspect(_v!.value) : null),
          radius: 14,
          /* the preview paints its own dark surface: the frame must not add one behind it */
          color: Colors.transparent,
          child: GestureDetector(
            onTap: _toggle,
            child: Stack(children: [
              Positioned.fill(
                child: ColoredBox(
                  color: const Color(0xFF141024),
                  child: ready ? VideoPlayer(_v!) : Center(child: Icon(Icons.video_file_outlined, size: 30, color: t.dark ? const Color(0x38FFFFFF) : const Color(0x332D2563))),
                ),
              ),
              if (!_playing)
                Center(
                  child: Container(
                    width: 56,
                    height: 56,
                    decoration: const BoxDecoration(color: Color(0x73000000), shape: BoxShape.circle),
                    child: const Icon(Icons.play_arrow_rounded, size: 32, color: Colors.white),
                  ),
                ),
              PositionedDirectional(top: 8, start: 8, child: onMediaBtn(icon: Icons.delete_outline_rounded, onTap: _clear, tooltip: 'حذف الفيديو')),
              PositionedDirectional(top: 8, end: 8, child: onMediaBtn(icon: Icons.video_file_outlined, onTap: _pick, tooltip: 'غيّر الفيديو', pill: true, label: 'غيّر الفيديو')),
              PositionedDirectional(
                start: 0,
                end: 0,
                bottom: 0,
                child: Container(
                  padding: const EdgeInsetsDirectional.only(start: 10, end: 10, top: 16, bottom: 8),
                  decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x00000000), Color(0xB3000000)])),
                  child: ready
                      ? ValueListenableBuilder<VideoPlayerValue>(
                          valueListenable: _v!,
                          builder: (_, v, __) {
                            final total = v.duration.inMilliseconds;
                            final frac = total <= 0 ? 0.0 : (v.position.inMilliseconds / total).clamp(0.0, 1.0);
                            return PlayerScrub(frac: frac, time: '${mmss(v.position.inSeconds)} / ${mmss(v.duration.inSeconds)}', onSeek: _seekTo);
                          },
                        )
                      : PlayerScrub(frac: 0, time: '${mmss(0)} / ${mmss((_ms / 1000).round())}', onSeek: _seekTo),
                ),
              ),
            ]),
          ),
        ),
        if (_durs != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              _durLine(_durs!),
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: _durs!.audioShort ? const Color(0xFFE5484D) : (t.dark ? const Color(0x8FFFFFFF) : const Color(0x8F2D2563)),
              ),
            ),
          ),
      ]),
    );
  }
}

/// the length of a file the admin picked from the phone, read from the file
/// itself so a library item shows the same «name · size · mm:ss» line a
/// recording made inside the app shows
Future<int> mediaDurationMs(String path, String kind) async {
  try {
    if (kind == 'audio') {
      final p = AudioPlayer();
      final d = await p.setFilePath(path);
      await p.dispose();
      return d?.inMilliseconds ?? 0;
    }
    final c = VideoPlayerController.file(File(path));
    await c.initialize();
    final ms = c.value.duration.inMilliseconds;
    await c.dispose();
    return ms;
  } catch (_) {
    return 0;
  }
}
