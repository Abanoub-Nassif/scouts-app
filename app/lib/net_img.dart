import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// Network image kept on disk by URL: shows instantly from the 2nd launch on, no spinner.
class NetImg extends StatelessWidget {
  final String url;
  final BoxFit fit;
  final double? width, height;
  final Alignment alignment;
  final Widget? loading, error;
  const NetImg(this.url, {super.key, this.fit = BoxFit.cover, this.width, this.height, this.loading, this.error, this.alignment = const Alignment(0, -0.6)});
  @override
  Widget build(BuildContext context) => kIsWeb
      ? Image.network(url, fit: fit, width: width, height: height, alignment: alignment,
          loadingBuilder: (c, ch, p) => p == null || loading == null ? ch : loading!,
          errorBuilder: (_, __, ___) => error ?? const SizedBox.shrink())
      : CachedNetworkImage(
        imageUrl: url, fit: fit, width: width, height: height, alignment: alignment,
        fadeInDuration: Duration.zero, fadeOutDuration: Duration.zero,
        placeholder: loading == null ? null : (_, __) => loading!,
        errorWidget: (_, __, ___) => error ?? const SizedBox.shrink(),
      );
}
