import 'dart:async';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import 'tmp.dart';

/// the longest clip the app records, same limit the phone's camera was given
const capMax = Duration(minutes: 5);

/// Opens the app's own camera and returns the recorded clip.
///
/// The phone's camera app was what produced clips whose sound stops early (measured: 3.557s of
/// audio under 7.006s of video), so the recording is driven here instead, where the file it makes
/// can be measured. A device with no camera, or one where the camera permission was refused, falls
/// back to the system picker so a member can still upload.
Future<XFile?> recordClip(BuildContext ctx) async {
  List<CameraDescription> cams;
  try {
    cams = await availableCameras();
  } catch (_) {
    cams = const [];
  }
  if (cams.isEmpty) {
    return ImagePicker().pickVideo(source: ImageSource.camera, maxDuration: capMax);
  }
  if (!ctx.mounted) return null;
  final r = await Navigator.of(ctx).push<Object>(MaterialPageRoute(
    fullscreenDialog: true,
    builder: (_) => CamPage(cams: cams),
  ));
  if (r is XFile) return r;
  /* the permission was refused: the system camera app has its own, so the member is not stuck */
  if (r == 'denied') {
    return ImagePicker().pickVideo(source: ImageSource.camera, maxDuration: capMax);
  }
  return null;
}

class CamPage extends StatefulWidget {
  const CamPage({super.key, required this.cams});

  final List<CameraDescription> cams;

  @override
  State<CamPage> createState() => _CamPageState();
}

class _CamPageState extends State<CamPage> with WidgetsBindingObserver {
  CameraController? _c;
  String _err = '';
  bool _rec = false, _torch = false, _busy = false, _opening = false;
  int _ms = 0;
  int _which = 0;
  Timer? _tick;
  final Stopwatch _sw = Stopwatch();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _open();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _tick?.cancel();
    final c = _c;
    _c = null;
    if (c != null) {
      try {
        unawaited(c.dispose());
      } catch (_) {}
    }
    super.dispose();
  }

  /// CameraX unbinds the camera the moment the app leaves the foreground, so the controller has to
  /// go with it: one kept across that throws on its next call. A recording in progress cannot
  /// survive it either, and a clip lost silently is worse than one lost with a word.
  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.inactive || s == AppLifecycleState.paused) {
      if (_rec) {
        unawaited(_lost());
      } else {
        _drop();
      }
    } else if (s == AppLifecycleState.resumed) {
      if (_c == null) _open();
    }
  }

  CameraDescription get _cam => widget.cams[_which % widget.cams.length];

  void _drop() {
    final c = _c;
    _c = null;
    if (c == null) return;
    try {
      unawaited(c.dispose());
    } catch (_) {}
    if (mounted) setState(() {});
  }

  Future<void> _lost() async {
    _tick?.cancel();
    _sw.stop();
    final c = _c;
    if (mounted) {
      setState(() {
        _rec = false;
        _busy = false;
        _ms = 0;
      });
    }
    String p = '';
    try {
      final f = await c?.stopVideoRecording();
      p = f?.path ?? '';
    } catch (_) {}
    if (p.isNotEmpty) dropTemp(p);
    /* the camera went with the foreground: a controller kept here looks alive on the next resume,
       leaves the preview black and throws on the record button */
    _drop();
    _say('التسجيل اتلغى لأن التطبيق خرج من المقدمة');
  }

  Future<void> _open() async {
    if (_opening) return;
    _opening = true;
    try {
      final old = _c;
      _c = null;
      try {
        await old?.dispose();
      } catch (_) {}
      if (!mounted) return;
      setState(() {
        _err = '';
        _torch = false;
      });
      final c = CameraController(_cam, ResolutionPreset.high, enableAudio: true);
      try {
        await c.initialize();
      } catch (e) {
        try {
          await c.dispose();
        } catch (_) {}
        final code = e is CameraException ? e.code.toLowerCase() : '';
        if (code.contains('denied') || code.contains('permission')) {
          /* refused once: hand it to the system camera rather than leaving the member here */
          if (mounted) Navigator.of(context).pop('denied');
          return;
        }
        if (mounted) setState(() => _err = 'مش قادر أفتح الكاميرا');
        return;
      }
      if (!mounted) {
        try {
          await c.dispose();
        } catch (_) {}
        return;
      }
      setState(() => _c = c);
    } finally {
      _opening = false;
    }
  }

  void _say(String m) {
    if (!mounted) return;
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content: Text(m)));
  }

  Future<void> _start() async {
    final c = _c;
    if (c == null || _rec || _busy || _opening || !c.value.isInitialized) return;
    setState(() => _busy = true);
    try {
      await c.startVideoRecording();
    } catch (_) {
      if (mounted) setState(() => _busy = false);
      _say('مش قادر أبدأ التسجيل');
      return;
    }
    _sw
      ..reset()
      ..start();
    _tick = Timer.periodic(const Duration(milliseconds: 200), (_) {
      if (!mounted) return;
      setState(() => _ms = _sw.elapsedMilliseconds);
      if (_sw.elapsed >= capMax) _stop();
    });
    if (mounted) {
      setState(() {
        _rec = true;
        _busy = false;
        _ms = 0;
      });
    }
  }

  Future<void> _stop() async {
    final c = _c;
    if (c == null || !_rec) return;
    _tick?.cancel();
    _sw.stop();
    setState(() {
      _rec = false;
      _busy = true;
    });
    XFile? f;
    try {
      f = await c.stopVideoRecording();
    } catch (_) {}
    if (!mounted) return;
    setState(() => _busy = false);
    if (f == null || f.path.isEmpty) {
      _say('التسجيل ما اتحفظش');
      return;
    }
    Navigator.of(context).pop(f);
  }

  Future<void> _flip() async {
    if (_rec || _busy || _opening || widget.cams.length < 2) return;
    setState(() => _which++);
    await _open();
  }

  Future<void> _fromGallery() async {
    try {
      final f = await ImagePicker().pickVideo(source: ImageSource.gallery);
      if (f != null && f.path.isNotEmpty && mounted) Navigator.of(context).pop(f);
    } catch (_) {
      _say('مش قادر أفتح المعرض');
    }
  }

  Future<void> _toggleTorch() async {
    final c = _c;
    if (c == null || _rec) return;
    try {
      await c.setFlashMode(_torch ? FlashMode.off : FlashMode.torch);
      setState(() => _torch = !_torch);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final c = _c;
    final ready = c != null && c.value.isInitialized;
    return PopScope(
      canPop: !_rec,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _stop();
      },
      child: Scaffold(
        backgroundColor: Colors.black,
        body: SafeArea(
          child: Stack(children: [
            Positioned.fill(
              child: ready
                  ? Center(child: CameraPreview(c))
                  : Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(mainAxisSize: MainAxisSize.min, children: [
                          Text(_err.isEmpty ? 'بجهّز الكاميرا…' : _err,
                              textAlign: TextAlign.center,
                              style: const TextStyle(color: Colors.white70, fontSize: 14, fontWeight: FontWeight.w700)),
                          if (_err.isNotEmpty) ...[
                            const SizedBox(height: 18),
                            _Wide(icon: Icons.photo_library_rounded, label: 'اختار من المعرض', onTap: _fromGallery),
                            const SizedBox(height: 10),
                            _Wide(icon: Icons.refresh_rounded, label: 'جرّب الكاميرا تاني', onTap: _open),
                          ],
                        ]),
                      ),
                    ),
            ),
            PositionedDirectional(
              top: 6,
              end: 6,
              child: _Round(icon: Icons.close_rounded, onTap: () {
                if (_rec) {
                  _say('وقف التسجيل الأول');
                  return;
                }
                Navigator.of(context).pop();
              }, tooltip: 'قفل'),
            ),
            PositionedDirectional(
              top: 6,
              start: 6,
              child: Row(children: [
                if (widget.cams.length > 1) _Round(icon: Icons.cameraswitch_rounded, onTap: _flip, tooltip: 'كاميرا تانية'),
                if (widget.cams.length > 1) const SizedBox(width: 8),
                _Round(icon: _torch ? Icons.flash_on_rounded : Icons.flash_off_rounded, onTap: _toggleTorch, tooltip: 'الكشاف'),
              ]),
            ),
            if (_rec)
              Positioned(
                top: 14,
                left: 0,
                right: 0,
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(color: const Color(0xB3000000), borderRadius: BorderRadius.circular(20)),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Container(width: 8, height: 8, decoration: const BoxDecoration(color: Color(0xFFE5484D), shape: BoxShape.circle)),
                      const SizedBox(width: 7),
                      Text(_clock(_ms), style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w800)),
                    ]),
                  ),
                ),
              ),
            Positioned(
              bottom: 22,
              left: 0,
              right: 0,
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                GestureDetector(
                  onTap: !ready || _busy ? null : (_rec ? _stop : _start),
                  child: Container(
                    width: 76,
                    height: 76,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: _rec ? const Color(0xFFE5484D) : Colors.white24,
                      border: Border.all(color: Colors.white, width: 3),
                    ),
                    child: Icon(_rec ? Icons.stop_rounded : Icons.videocam_rounded, color: Colors.white, size: 34),
                  ),
                ),
                const SizedBox(height: 10),
                Text(_rec ? 'دوس توقف' : 'دوس تسجّل — أقصى حاجة 5 دقايق',
                    style: const TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.w700)),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

String _clock(int ms) {
  final s = ms ~/ 1000;
  return '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
}

class _Round extends StatelessWidget {
  const _Round({required this.icon, required this.onTap, this.tooltip});

  final IconData icon;
  final VoidCallback onTap;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final b = GestureDetector(
      onTap: onTap,
      child: Container(
        width: 42,
        height: 42,
        margin: const EdgeInsets.all(6),
        decoration: const BoxDecoration(color: Color(0x73000000), shape: BoxShape.circle),
        child: Icon(icon, color: Colors.white, size: 22),
      ),
    );
    return tooltip == null ? b : Tooltip(message: tooltip!, child: b);
  }
}

/// a labelled button for the camera's failure state
class _Wide extends StatelessWidget {
  const _Wide({required this.icon, required this.label, required this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        decoration: BoxDecoration(color: const Color(0x33FFFFFF), borderRadius: BorderRadius.circular(14), border: Border.all(color: const Color(0x55FFFFFF))),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, color: Colors.white, size: 18),
          const SizedBox(width: 8),
          Text(label, style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w800)),
        ]),
      ),
    );
  }
}
