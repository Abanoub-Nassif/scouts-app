import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// Network image kept on disk by URL: shows instantly from the 2nd launch on, no spinner.
class NetImg extends StatefulWidget {
  final String url;
  final BoxFit fit;
  final double? width, height;
  final Alignment alignment;
  final Widget? loading, error;
  /// reports the picture's own width/height as soon as it is known, so a frame
  /// around it can take the picture's aspect instead of guessing one
  final void Function(int w, int h)? onSize;
  const NetImg(this.url, {super.key, this.fit = BoxFit.cover, this.width, this.height, this.loading, this.error, this.alignment = const Alignment(0, -0.6), this.onSize});
  @override
  State<NetImg> createState() => _NetImgState();
}

class _NetImgState extends State<NetImg> {
  ImageStream? _stream;
  ImageStreamListener? _listener;

  @override
  void initState() {
    super.initState();
    _watch();
  }

  @override
  void didUpdateWidget(NetImg old) {
    super.didUpdateWidget(old);
    if (old.url != widget.url) { _stop(); _watch(); }
  }

  void _watch() {
    final cb = widget.onSize;
    if (cb == null || widget.url.isEmpty) return;
    final ImageProvider p = kIsWeb ? NetworkImage(widget.url) : CachedNetworkImageProvider(widget.url);
    final s = p.resolve(ImageConfiguration.empty);
    final l = ImageStreamListener(
      (info, _) => cb(info.image.width, info.image.height),
      onError: (_, __) {},
    );
    _stream = s;
    _listener = l;
    s.addListener(l);
  }

  void _stop() {
    if (_stream != null && _listener != null) _stream!.removeListener(_listener!);
    _stream = null;
    _listener = null;
  }

  @override
  void dispose() {
    _stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final url = widget.url, fit = widget.fit, w = widget.width, h = widget.height, al = widget.alignment, ld = widget.loading, er = widget.error;
    return kIsWeb
        ? Image.network(url, fit: fit, width: w, height: h, alignment: al,
            loadingBuilder: (c, ch, p) => p == null || ld == null ? ch : ld,
            errorBuilder: (_, __, ___) => er ?? const SizedBox.shrink())
        : CachedNetworkImage(
          imageUrl: url, fit: fit, width: w, height: h, alignment: al,
          fadeInDuration: Duration.zero, fadeOutDuration: Duration.zero,
          placeholder: ld == null ? null : (_, __) => ld,
          errorWidget: (_, __, ___) => er ?? const SizedBox.shrink(),
        );
  }
}
