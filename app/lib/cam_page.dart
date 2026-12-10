import 'dart:async';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

/// the longest clip the app records, same limit the phone's camera was given
const capMax = Duration(minutes: 5);

/// Opens the app's own camera and returns the recorded clip.
///
/// The phone's camera app was what produced clips whose sound stops early (measured: 3.557s of
/// audio under 7.006s of video), so the recording is driven here instead, where the file it makes
/// can be measured. If this device exposes no camera, the system picker is used as before.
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
  return Navigator.of(ctx).push<XFile>(MaterialPageRoute(
    fullscreenDialog: true,
    builder: (_) => CamPage(cams: cams),
  ));
}

class CamPage extends StatefulWidget {
  const CamPage({super.key, required this.cams});

  final List<CameraDescription> cams;

  @override
  State<CamPage> createState() => _CamPageState();
}

class _CamPageState extends State<CamPage> {
  CameraController? _c;
  String _err = '';
  bool _rec = false, _torch = false, _busy = false;
  int _ms = 0;
  int _which = 0;
  Timer? _tick;
  final Stopwatch _sw = Stopwatch();

  @override
  void initState() {
    super.initState();
    _open();
  }

  @override
  void dispose() {
    _tick?.cancel();
    _c?.dispose();
    super.dispose();
  }

  CameraDescription get _cam => widget.cams[_which % widget.cams.length];

  Future<void> _open() async {
    final old = _c;
    _c = null;
    try {
      await old?.dispose();
    } catch (_) {}
    final c = CameraController(_cam, ResolutionPreset.high, enableAudio: true);
    try {
      await c.initialize();
    } catch (_) {
      try {
        await c.dispose();
      } catch (_) {}
      if (mounted) setState(() => _err = 'مش قادر أفتح الكاميرا');
      return;
    }
    if (!mounted) {
      try {
        await c.dispose();
      } catch (_) {}
      return;
    }
    setState(() {
      _c = c;
      _err = '';
      _torch = false;
    });
  }

  void _say(String m) {
    if (!mounted) return;
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content: Text(m)));
  }

  Future<void> _start() async {
    final c = _c;
    if (c == null || _rec || _busy || !c.value.isInitialized) return;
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
    if (_rec || _busy || widget.cams.length < 2) return;
    setState(() => _which++);
    await _open();
  }

  Future<void> _toggleTorch() async {
    final c = _c;
    if (c == null || _rec) return;
    try {
      await c.setFlashMode(_torch ? FlashMode.off : FlashMode.torch);
      setState(() => _torch = !_torch);
    } catch (_) {}
  }

  Future<bool> _leave() async {
    if (_rec) await _stop();
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final c = _c;
    final ready = c != null && c.value.isInitialized;
    return PopScope(
      canPop: !_rec,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _leave();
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
                        child: Text(_err.isEmpty ? 'بجهّز الكاميرا…' : _err,
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: Colors.white70, fontSize: 14, fontWeight: FontWeight.w700)),
                      ),
                    ),
            ),
            PositionedDirectional(
              top: 6,
              end: 6,
              child: _Round(icon: Icons.close_rounded, onTap: () async {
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
