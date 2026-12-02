import 'dart:convert';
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

class _NetNoticeState extends State<NetNotice> with WidgetsBindingObserver {
  bool announcedOffline = false; /* the offline banner was really shown: only then "back online" makes sense */
  bool offline = false;
  bool shown = false;
  bool dismissed = false;
  bool? known;            /* null until the first reading */
  bool probing = false;
  Offset drag = Offset.zero;
  Timer? hideT, pingT;
  StreamSubscription? sub;

  @override
  void initState() {
    super.initState();
    sub = Connectivity().onConnectivityChanged.listen((r) {
      _probe(); /* an event alone proves nothing: check that the site really is unreachable */
    });
    WidgetsBinding.instance.addObserver(this);
    _probe();
    _schedule();
  }

  /* coming back from the background: the radio needs a moment, so wait and re-check quietly (never shows anything by itself) */
  @override
  void didChangeAppLifecycleState(AppLifecycleState st) {
    if (st == AppLifecycleState.resumed) { Future.delayed(const Duration(seconds: 3), () { if (mounted) _probe(); }); }
  }

  /* poll ~60s while online, ~8s while offline; one timer, always cancelled in dispose */
  void _schedule() {
    pingT?.cancel();
    pingT = Timer(Duration(seconds: offline ? 8 : 60), () async { await _probe(); _schedule(); });
  }

  Future<void> _probe() async {
    if (probing) return;
    probing = true;
    /* two checks with a short debounce: a radio that is just waking up (app resume, network handover) must not look like offline */
    var ok = false;
    for (var k = 0; k < 3 && !ok; k++) {
      ok = await _reachable();
      if (!ok && k < 2) await Future.delayed(const Duration(milliseconds: 2500));
      if (!mounted) { probing = false; return; }
    }
    probing = false;
    _apply(!ok);
  }

  Future<bool> _reachable() async {
    try {
      final r = await http
          .get(Uri.parse('https://abanoub-nassif.github.io/scouts-app/manifest.webmanifest?p=${DateTime.now().millisecondsSinceEpoch}'))
          .timeout(const Duration(seconds: 4));
      if(r.statusCode != 200 || r.isRedirect) return false;
      final body=jsonDecode(r.body);
      return body is Map && body['id']=='./' && body['name']=='كشافة مارمينا وأبي سيفين';
    } catch (_) {
      return false;
    }
  }

  void _apply(bool off) {
    if (!mounted) return;
    final first = known == null;
    if (!first && off == offline) return;
    known = off;
    final changed = off != offline;
    offline = off;
    hideT?.cancel();
    if (first && !off) return;              /* opened online: say nothing, no false "back online" */
    if (off) {
      announcedOffline = true;
      if (dismissed) return;
      setState(() { shown = true; drag = Offset.zero; });
      hideT = Timer(const Duration(milliseconds: 1800), () { if (mounted) setState(() => shown = false); });
    } else if (changed) {
      dismissed = false;
      if (!announcedOffline) { _schedule(); return; } /* never said offline, so no "back online" either */
      announcedOffline = false;
      setState(() { shown = true; drag = Offset.zero; });
      hideT = Timer(const Duration(milliseconds: 2200), () { if (mounted) setState(() => shown = false); });
    }
    _schedule();
  }

  @override
  void dispose() { WidgetsBinding.instance.removeObserver(this); hideT?.cancel(); pingT?.cancel(); sub?.cancel(); super.dispose(); }

  @override
  Widget build(BuildContext c) {
    final opacity = shown ? (1 - (drag.distance / 90).clamp(0.0, 1.0)).toDouble() : 0.0;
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
              offset: shown ? Offset(drag.dx / 300, drag.dy / 60) : const Offset(0, -1.4),
              child: AnimatedOpacity(
                duration: const Duration(milliseconds: 260),
                opacity: opacity,
                child: GestureDetector(
                  onPanUpdate: (d) => setState(() => drag += d.delta),
                  onPanEnd: (_) {
                    if (drag.distance > 40) { hideT?.cancel(); setState(() { shown = false; drag = Offset.zero; dismissed = offline; }); }
                    else { setState(() => drag = Offset.zero); }
                  },
                  child: Container(
                    margin: const EdgeInsets.fromLTRB(14, 62, 14, 0),
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    decoration: BoxDecoration(
                      color: offline ? const Color(0xB3141228) : const Color(0xE6165434),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: const Color(0x24FFFFFF)),
                      boxShadow: const [BoxShadow(color: Color(0x570A081E), blurRadius: 40, offset: Offset(0, 16))],
                    ),
                    child: Row(children: [
                      Icon(offline ? Icons.wifi_off_rounded : Icons.wifi_rounded, size: 18, color: offline ? const Color(0xFFFFB4B8) : const Color(0xFF8CE5A8)),
                      const SizedBox(width: 9),
                      Expanded(
                        child: Text(
                          offline ? 'انت أوفلاين، التطبيق شغال من آخر نسخة' : 'انت أونلاين تاني',
                          style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w700, height: 1.5),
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
