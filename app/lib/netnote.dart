import 'dart:async';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:http/http.dart' as http;
import 'package:flutter/material.dart';

/// Same notice as the site: shows itself when the connection drops, hides when it
/// comes back, and can be swiped up like a notification.
class NetNotice extends StatefulWidget {
  final Widget child;
  const NetNotice({super.key, required this.child});
  @override
  State<NetNotice> createState() => _NetNoticeState();
}

class _NetNoticeState extends State<NetNotice> {
  bool offline = false;
  bool shown = false;
  bool dismissed = false;
  double drag = 0;
  Timer? hideT, pingT;
  StreamSubscription? sub;
  bool started = false;

  @override
  void initState() {
    super.initState();
    Connectivity().checkConnectivity().then(_update);
    sub = Connectivity().onConnectivityChanged.listen(_update);
    /* the platform flags are unreliable on web and on a phone that is "connected"
       to a dead wifi, so also probe a tiny file every few seconds */
    pingT = Timer.periodic(const Duration(seconds: 6), (_) async {
      final ok = await _reachable();
      _set(!ok);
    });
  }

  Future<bool> _reachable() async {
    try {
      final r = await http
          .head(Uri.parse('https://abanoub-nassif.github.io/scouts-app/manifest.webmanifest?p=${DateTime.now().millisecondsSinceEpoch}'))
          .timeout(const Duration(seconds: 3));
      return r.statusCode < 500;
    } catch (_) {
      return false;
    }
  }

  bool _isOffline(List<ConnectivityResult> r) => r.isEmpty || r.every((x) => x == ConnectivityResult.none);

  void _update(List<ConnectivityResult> r) => _set(_isOffline(r));

  void _set(bool off) {
    if (!started) { started = true; offline = off; return; }   /* first reading is not a change */
    if (off == offline) return;
    offline = off;
    hideT?.cancel();
    if (off) {
      if (dismissed) return;
      setState(() { shown = true; drag = 0; });
    } else {
      dismissed = false;
      setState(() { shown = true; drag = 0; });
      hideT = Timer(const Duration(milliseconds: 2600), () { if (mounted) setState(() => shown = false); });
    }
  }

  @override
  void dispose() { hideT?.cancel(); sub?.cancel(); super.dispose(); }

  @override
  Widget build(BuildContext c) {
    final opacity = shown ? (1 - (drag / -70).clamp(0.0, 1.0)).toDouble() : 0.0;
    return Stack(children: [
      widget.child,
      Positioned(
        top: 0, left: 0, right: 0,
        child: SafeArea(
          bottom: false,
          child: IgnorePointer(
            ignoring: !shown,
            child: AnimatedSlide(
              duration: const Duration(milliseconds: 420),
              curve: Curves.easeOutCubic,
              offset: Offset(0, shown ? drag / 120 : -1.4),
              child: AnimatedOpacity(
                duration: const Duration(milliseconds: 260),
                opacity: opacity,
                child: GestureDetector(
                  onVerticalDragUpdate: (d) { if (d.delta.dy < 0) setState(() => drag = (drag + d.delta.dy).clamp(-120, 0)); },
                  onVerticalDragEnd: (_) {
                    if (drag < -36) { setState(() { shown = false; drag = 0; dismissed = true; }); }
                    else { setState(() => drag = 0); }
                  },
                  child: Container(
                    margin: const EdgeInsets.fromLTRB(14, 10, 14, 0),
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    decoration: BoxDecoration(
                      color: const Color(0x9E141228),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: const Color(0x24FFFFFF)),
                      boxShadow: const [BoxShadow(color: Color(0x570A081E), blurRadius: 40, offset: Offset(0, 16))],
                    ),
                    child: Row(children: [
                      Icon(offline ? Icons.wifi_off_rounded : Icons.wifi_rounded, size: 18, color: offline ? const Color(0xFFFFB4B8) : const Color(0xFF8CE5A8)),
                      const SizedBox(width: 9),
                      Expanded(
                        child: Text(
                          offline ? 'انت أوفلاين، بس التطبيق شغال من آخر نسخة اتنزّلت عندك' : 'انت أونلاين تاني',
                          style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w700, height: 1.5),
                        ),
                      ),
                    ]),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ]);
  }
}
