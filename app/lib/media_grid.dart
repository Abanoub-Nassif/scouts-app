import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'net_img.dart';

/// Facebook-style multi-photo block. The layout is chosen by the SHAPE of the photos, not only the count:
/// 1 = whole photo (ratio kept, clamped 4:5..2:1); 2 wide = stacked, 2 tall = side by side;
/// 3 = first photo big (left if tall, top if wide) + two; 4 = 2x2 (or wide top + row of 3);
/// 5+ = two on top, three below, "+N" on the last. Crops are anchored near the top so faces stay in.
class MediaGrid extends StatefulWidget {
  final List<String> urls;
  final void Function(int index)? onTap;
  final Color placeholder;
  /// post page: photos stacked one under the other, each its own rounded frame, real shape kept
  final bool stack;
  const MediaGrid({super.key, required this.urls, this.onTap, required this.placeholder, this.stack = false});
  @override
  State<MediaGrid> createState() => _MediaGridState();
}

class _MediaGridState extends State<MediaGrid> {
  final Map<String, double> _ar = {};
  final List<ImageStream> _streams = [];
  final List<ImageStreamListener> _ls = [];

  @override
  void initState() { super.initState(); _resolve(); }
  @override
  void didUpdateWidget(MediaGrid o) { super.didUpdateWidget(o); if (o.urls.join('|') != widget.urls.join('|')) { _drop(); _resolve(); } }
  void _drop() { for (var i = 0; i < _streams.length; i++) { _streams[i].removeListener(_ls[i]); } _streams.clear(); _ls.clear(); }
  @override
  void dispose() { _drop(); super.dispose(); }

  void _resolve() {
    for (final u in (widget.stack ? widget.urls : widget.urls.take(5))) {
      if (_ar.containsKey(u)) continue;
      final ImageProvider p = kIsWeb ? NetworkImage(u) : CachedNetworkImageProvider(u);
      final s = p.resolve(const ImageConfiguration());
      late ImageStreamListener l;
      l = ImageStreamListener((info, _) {
        final w = info.image.width.toDouble(), h = info.image.height.toDouble();
        if (mounted && h > 0 && w > 0) setState(() => _ar[u] = w / h);
      }, onError: (_, __) {});
      s.addListener(l);
      _streams.add(s); _ls.add(l);
    }
  }

  // 0 = wide, 1 = square-ish, 2 = tall
  int _shape(String u) { final a = _ar[u]; if (a == null) return 1; return a > 1.15 ? 0 : (a < 0.87 ? 2 : 1); }

  Widget _tile(int i, {Widget? over}) {
    final u = widget.urls[i];
    return ClipRRect(borderRadius: BorderRadius.circular(12), child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: widget.onTap == null ? null : () => widget.onTap!(i),
      child: Stack(fit: StackFit.expand, children: [
        Container(color: widget.placeholder),
        NetImg(u, fit: BoxFit.cover, loading: Container(color: widget.placeholder)),
        if (over != null) over,
      ]),
    ));
  }

  @override
  Widget build(BuildContext c) {
    final n = widget.urls.length;
    if (n == 0) return const SizedBox.shrink();
    const g = 4.0;
    if (widget.stack) {
      final k = widget.urls.length;
      return Column(children: [
        for (var i = 0; i < k; i++) ...[
          if (i > 0) const SizedBox(height: 6),
          AspectRatio(
            aspectRatio: (_ar[widget.urls[i]] ?? 4 / 3).clamp(0.6, 2.0),
            child: ClipRRect(borderRadius: BorderRadius.circular(14), child: Stack(fit: StackFit.expand, children: [
              _tile(i),
              if (k > 1) Positioned(top: 8, left: 8, child: IgnorePointer(child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(color: const Color(0x73000000), borderRadius: BorderRadius.circular(10)),
                child: Directionality(textDirection: TextDirection.ltr, child: Row(mainAxisSize: MainAxisSize.min, children: [Text('${i + 1}', style: const TextStyle(color: Colors.white, fontSize: 11)), const Text(' / ', style: TextStyle(color: Colors.white, fontSize: 11)), Text('$k', style: const TextStyle(color: Colors.white, fontSize: 11))]))))),
            ])),
          ),
        ],
      ]);
    }
    return LayoutBuilder(builder: (ctx, bc) {
        final W = bc.maxWidth;
        final sh = [for (final u in widget.urls) _shape(u)];
        if (n == 1) {
          final a = (_ar[widget.urls[0]] ?? 4 / 3).clamp(0.8, 2.0);
          return SizedBox(width: W, height: W / a, child: _tile(0));
        }
        if (n == 2) {
          final bothWide = sh[0] == 0 && sh[1] == 0;
          if (bothWide) {
            final h = W * .56;
            return SizedBox(width: W, height: h * 2 + g, child: Column(children: [
              SizedBox(height: h, width: W, child: _tile(0)), const SizedBox(height: g),
              SizedBox(height: h, width: W, child: _tile(1)),
            ]));
          }
          return SizedBox(width: W, height: W * .9, child: Row(children: [
            Expanded(child: _tile(0)), const SizedBox(width: g), Expanded(child: _tile(1)),
          ]));
        }
        if (n == 3) {
          if (sh[0] == 0) {
            final top = W * .6, bot = W * .46;
            return SizedBox(width: W, height: top + g + bot, child: Column(children: [
              SizedBox(height: top, width: W, child: _tile(0)), const SizedBox(height: g),
              SizedBox(height: bot, child: Row(children: [Expanded(child: _tile(1)), const SizedBox(width: g), Expanded(child: _tile(2))])),
            ]));
          }
          return SizedBox(width: W, height: W, child: Row(children: [
            Expanded(child: _tile(0)), const SizedBox(width: g),
            Expanded(child: Column(children: [Expanded(child: _tile(1)), const SizedBox(height: g), Expanded(child: _tile(2))])),
          ]));
        }
        if (n == 4) {
          if (sh[0] == 0) {
            final top = W * .6, bot = (W - 2 * g) / 3;
            return SizedBox(width: W, height: top + g + bot, child: Column(children: [
              SizedBox(height: top, width: W, child: _tile(0)), const SizedBox(height: g),
              SizedBox(height: bot, child: Row(children: [Expanded(child: _tile(1)), const SizedBox(width: g), Expanded(child: _tile(2)), const SizedBox(width: g), Expanded(child: _tile(3))])),
            ]));
          }
          return SizedBox(width: W, height: W, child: Column(children: [
            Expanded(child: Row(children: [Expanded(child: _tile(0)), const SizedBox(width: g), Expanded(child: _tile(1))])), const SizedBox(height: g),
            Expanded(child: Row(children: [Expanded(child: _tile(2)), const SizedBox(width: g), Expanded(child: _tile(3))])),
          ]));
        }
        final more = n - 5;
        final top = W * .5, bot = (W - 2 * g) / 3;
        final badge = more > 0
            ? Container(color: const Color(0x99000000), alignment: Alignment.center, child: Text('+$more', style: const TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w700)))
            : null;
        return SizedBox(width: W, height: top + g + bot, child: Column(children: [
          SizedBox(height: top, child: Row(children: [Expanded(child: _tile(0)), const SizedBox(width: g), Expanded(child: _tile(1))])), const SizedBox(height: g),
          SizedBox(height: bot, child: Row(children: [Expanded(child: _tile(2)), const SizedBox(width: g), Expanded(child: _tile(3)), const SizedBox(width: g), Expanded(child: _tile(4, over: badge))])),
        ]));
      });
  }
}
