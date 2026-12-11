import 'site_tokens.dart' show overlayFor;
import 'bg_dl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:background_downloader/background_downloader.dart';
import 'dart:io';
import 'net_img.dart';
import 'dart:typed_data';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'main.dart' show appToast;

const _ch = MethodChannel('com.marmina.scouts/files');

/// site #imgv: dark full-screen viewer with close, zoom -, %, zoom +, download; pinch / pan / double tap,
/// and swipe sideways to the other images of the post.
class ImageViewer extends StatefulWidget {
  final List<String> urls;
  final int start;
  final String name;
  const ImageViewer({super.key, required this.urls, this.start = 0, this.name = 'scouts'});
  static Future<void> open(BuildContext c, List<String> urls, int start, String name) => Navigator.of(c, rootNavigator: true).push(PageRouteBuilder<void>(
        opaque: true,
        transitionDuration: const Duration(milliseconds: 180),
        pageBuilder: (_, __, ___) => Directionality(textDirection: TextDirection.rtl, child: ImageViewer(urls: urls, start: start, name: name)),
        transitionsBuilder: (_, a, __, ch) => FadeTransition(opacity: a, child: ch),
      ));
  @override
  State<ImageViewer> createState() => _ImageViewerState();
}

class _ImageViewerState extends State<ImageViewer> {
  late final PageController pc = PageController(initialPage: widget.start);
  late final List<TransformationController> tcs = List.generate(widget.urls.length, (_) => TransformationController());
  late int cur = widget.start;
  bool saving = false;
  Size box = Size.zero;

  /// 1.0 in the controller is the picture fitted inside the frame (the whole picture).
  /// [_fit] is the opening size, the picture at the width of the screen; the percentage
  /// on screen is measured from it, so the viewer opens at 100%.
  final Map<int, double> _fit = {};
  double get scale => tcs[cur].value.getMaxScaleOnAxis();
  double _base(int i) => _fit[i] ?? 1.0;
  double get _max => 4 * _base(cur);

  void _place(int i, double s) {
    final c = Offset(box.width / 2, box.height / 2);
    tcs[i].value = Matrix4.identity()..translate(c.dx, c.dy)..scale(s)..translate(-c.dx, -c.dy);
    if (mounted) setState(() {});
  }

  /// the picture's own size arrives with its first frame: open it at the width of the
  /// screen (never past its own pixels) and remember the factor that does that
  void _fitWidth(int i, int w, int h) {
    if (w <= 0 || h <= 0 || box.width <= 0 || box.height <= 0) return;
    final a = w / h;
    final shown = (box.width / box.height > a) ? box.height * a : box.width; // the width BoxFit.contain gives it
    final want = w.toDouble() < box.width ? w.toDouble() : box.width;
    final k = shown <= 0 ? 1.0 : (want / shown).clamp(1.0, 4.0).toDouble();
    if (_base(i) == k) return;
    _fit[i] = k;
    _place(i, k);
  }

  void _zoom(double k) {
    final t = tcs[cur];
    final s = (scale * k).clamp(1.0, _max);
    if (s <= 1.01) { t.value = Matrix4.identity(); setState(() {}); return; }
    final c = Offset(box.width / 2, box.height / 2);
    // zoom about the middle of the screen
    final cs = scale;
    final m = Matrix4.identity()..translate(c.dx, c.dy)..scale(s / cs)..translate(-c.dx, -c.dy);
    t.value = m * t.value;
    setState(() {});
  }

  @override
  void dispose() { pc.dispose(); for (final t in tcs) { t.dispose(); } super.dispose(); }

  String _ext(Uint8List b) => (b.length > 3 && b[0] == 0xFF && b[1] == 0xD8) ? 'jpg' : (b.length > 3 && b[0] == 0x52 && b[1] == 0x49) ? 'webp' : 'png';

  Future<void> _save() async {
    if (saving) return;
    setState(() => saving = true);
    try {
      if (kIsWeb) { throw 'web'; }
      // real download task: progress notification at the top, tapping the finished one opens the image
      final stamp = DateTime.now().millisecondsSinceEpoch;
      final fname = 'scouts-${widget.name}-${cur + 1}-$stamp.img';
      final ok = await Bg.run(DownloadTask(
        taskId: 'img-$stamp', url: widget.urls[cur], filename: fname,
        baseDirectory: BaseDirectory.applicationDocuments, directory: 'downloads/images',
        updates: Updates.statusAndProgress, retries: 2, displayName: 'صورة ${cur + 1}',
      ), (_) {});
      if (!ok) throw 'http';
      final dir = await getApplicationDocumentsDirectory();
      final file = File('${dir.path}/downloads/images/$fname');
      final bytes = await file.readAsBytes();
      if (bytes.length < 600) throw 'http';
      final ext = _ext(bytes);
      final r = (bodyBytes: bytes);
      final res = await _ch.invokeMethod<String>('saveImage', {'bytes': r.bodyBytes, 'name': 'scouts-${widget.name}-${cur + 1}.$ext', 'mime': ext == 'jpg' ? 'image/jpeg' : ext == 'webp' ? 'image/webp' : 'image/png'}) ?? '';
      if (!mounted) return;
      if (res.startsWith('saved')) {
        final parts = res.split('|');
        appToast(context, parts.length > 2 && parts[2].isNotEmpty ? 'اتحمّلت الصورة (المعرض > Scouts)' : 'اتحمّلت الصورة');
      }
    } catch (_) {
      if (mounted) appToast(context, 'مقدرتش أنزّل الصورة، جرّب تاني', true);
    }
    if (mounted) setState(() => saving = false);
  }

  Widget _btn(IconData i, VoidCallback? on) => GestureDetector(
        onTap: on,
        child: Opacity(opacity: on == null ? .4 : 1, child: Container(width: 40, height: 40, decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), border: Border.all(color: const Color(0x38FFFFFF))), child: Icon(i, color: Colors.white, size: 22))),
      );

  @override
  Widget build(BuildContext c) {
    final multi = widget.urls.length > 1;
    return AnnotatedRegion<SystemUiOverlayStyle>(value: overlayFor(true), child: Scaffold(
      backgroundColor: const Color(0xFF090718),
      body: SafeArea(
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
            child: Row(children: [
              _btn(Icons.close, () => Navigator.of(c).pop()),
              const SizedBox(width: 8),
              _btn(Icons.zoom_out, () => _zoom(1 / 1.4)),
              SizedBox(width: 54, child: Center(child: Text('${(scale / _base(cur) * 100).round()}%', style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w700)))),
              _btn(Icons.zoom_in, () => _zoom(1.4)),
              if (multi) Padding(padding: const EdgeInsets.symmetric(horizontal: 12), child: Text('${cur + 1} / ${widget.urls.length}', style: const TextStyle(color: Color(0xCCFFFFFF), fontSize: 13, fontWeight: FontWeight.w700))),
              const Spacer(),
              GestureDetector(
                onTap: saving ? null : _save,
                child: Container(height: 40, padding: const EdgeInsets.symmetric(horizontal: 14), alignment: Alignment.center, decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      saving ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2.4)) : const Icon(Icons.download_rounded, size: 18, color: Color(0xFF2D2563)),
                      const SizedBox(width: 6),
                      Text(saving ? 'بينزّل…' : 'تحميل', style: const TextStyle(color: Color(0xFF2D2563), fontWeight: FontWeight.w800, fontSize: 14)),
                    ])),
              ),
            ]),
          ),
          Expanded(
            child: LayoutBuilder(builder: (ctx, bc) {
              box = Size(bc.maxWidth, bc.maxHeight);
              return PageView.builder(
                controller: pc,
                reverse: false,
                physics: scale > _base(cur) + .05 ? const NeverScrollableScrollPhysics() : const PageScrollPhysics(),
                itemCount: widget.urls.length,
                onPageChanged: (i) => setState(() => cur = i),
                itemBuilder: (_, i) => GestureDetector(
                  onDoubleTap: () { final k = _base(i); final s = tcs[i].value.getMaxScaleOnAxis(); cur = i; _place(i, s > k * 1.05 ? k : (k * 2).clamp(1.0, 4.0).toDouble()); },
                  child: InteractiveViewer(
                    transformationController: tcs[i],
                    minScale: 1, maxScale: 4 * _base(i),
                    onInteractionUpdate: (_) { if (i == cur) setState(() {}); },
                    onInteractionEnd: (_) { if (i == cur) setState(() {}); },
                    child: SizedBox(width: bc.maxWidth, height: bc.maxHeight, child: NetImg(widget.urls[i], fit: BoxFit.contain, alignment: Alignment.center, width: bc.maxWidth, height: bc.maxHeight, onSize: (w, h) => _fitWidth(i, w, h),
                        loading: const Center(child: SizedBox(width: 30, height: 30, child: CircularProgressIndicator(strokeWidth: 3, color: Colors.white))),
                        error: const Center(child: Icon(Icons.broken_image_outlined, color: Colors.white54, size: 48)))),
                  ),
                ),
              );
            }),
          ),
        ]),
      ),
    ));
  }
}
