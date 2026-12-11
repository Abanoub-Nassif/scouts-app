import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'site_tokens.dart';

const cardSite = 'https://abanoub-nassif.github.io/scouts-app/';

/// What a card QR carries, exactly like the site's enc(). A member's card and an
/// admin's card are both a login token link; the owner's card never carries a
/// credential (nobody, not even a super admin, takes the owner's account) and
/// says who he is and nothing more.
String cardQrData(Map<String, dynamic> m) {
  final tok = '${m['tok'] ?? ''}'.trim();
  final r = '${m['r'] ?? ''}'.trim();
  if (r != 'owner' && tok.isNotEmpty) return '$cardSite#q=$tok';
  if (r.isNotEmpty && r != 'member') {
    final id = {'n': '${m['n'] ?? ''}', 'c': '${m['code'] ?? ''}', 'r': r};
    return 'SCOUTS1.' + base64Encode(utf8.encode(jsonEncode(id)));
  }
  return '';
}

/// the identity payload an admin's card carries, if this text is one
Map<String, dynamic>? decodeIdentityCard(String? text) {
  final t = (text ?? '').trim();
  final k = t.indexOf('SCOUTS1.');
  if (k < 0) return null;
  try {
    final j = jsonDecode(utf8.decode(base64Decode(t.substring(k + 8).trim())));
    if (j is Map && '${j['n'] ?? ''}'.isNotEmpty) return j.cast<String, dynamic>();
  } catch (_) {}
  return null;
}

String? cardToken(String? text) {
  final t = (text ?? '').trim();
  final m = RegExp(r'[?&#]q=([A-Za-z0-9]{24}(?:[A-Za-z0-9]{2})?)(?![A-Za-z0-9])').firstMatch(t);
  if (m != null) return m.group(1);
  if (RegExp(r'^[A-Za-z0-9]{24}(?:[A-Za-z0-9]{2})?$').hasMatch(t)) return t;
  return null;
}

/// the card carries a token; the token document holds the credentials
Future<String?> loginWithToken(String token) async {
  try {
    /* the same card scanned again is already in Firestore's own on-device cache: reading it from
       there removes the round trip that sat in front of every repeat scan. Nothing is copied into
       our own storage; a card the cache does not hold is read from the server. A card is revoked by
       rotating its password, never by deleting the document alone: deleting it would leave the
       cached credentials working on every phone that scanned it before, so the authoritative read
       below is what decides, not the cache. */
    final ref = FirebaseFirestore.instance.collection('qr').doc(token);
    /* serverAndCache: the server's answer when it can be reached, the cached copy only when it
       cannot. A card revoked on the server therefore cannot sign anyone in from a phone that
       scanned it before. A card is revoked by rotating its password, never by deleting the document
       alone: deleting it would leave a cached copy working offline. */
    final q = await ref.get(const GetOptions(source: Source.serverAndCache));
    if (!q.exists) return 'الكارت ده مش متسجل';
    final d = q.data()!;
    final pass = (d['p'] ?? '') as String;
    final email = (d['e'] ?? '') as String;
    if (pass.isEmpty || email.isEmpty) return 'الكارت ده مش شغال، كلم الأدمن';
    await FirebaseAuth.instance.signInWithEmailAndPassword(email: email, password: pass);
    return null;
  } catch (_) {
    return 'الكارت ده مش شغال، كلم الأدمن';
  }
}

class QrScanPage extends StatefulWidget {
  /// only for golden previews: stands in for the camera
  final Widget? fakeCamera;
  const QrScanPage({super.key, this.fakeCamera});
  @override
  State<QrScanPage> createState() => _QrScanPageState();
}

class _QrScanPageState extends State<QrScanPage> with TickerProviderStateMixin {
  MobileScannerController? controller;
  late final AnimationController line = AnimationController(vsync: this, duration: const Duration(milliseconds: 1800))..repeat(reverse: true);
  late final AnimationController pulse = AnimationController(vsync: this, duration: const Duration(milliseconds: 2400))..repeat(reverse: true);
  String msg = 'بيدور على الكود…';
  bool busy = false, err = false, done = false;

  @override
  void initState() {
    super.initState();
    if (widget.fakeCamera == null) controller = MobileScannerController(detectionSpeed: DetectionSpeed.unrestricted, facing: CameraFacing.back, formats: const [BarcodeFormat.qrCode], cameraResolution: const Size(1280, 960), autoStart: true);
  }

  void say(String t, {bool bad = false}) {
    if (mounted) setState(() { msg = t; err = bad; });
  }

  Future<void> handle(String? raw) async {
    if (busy) return;
    /* an admin's card carries identity, not a credential: it never signs in */
    final id = decodeIdentityCard(raw);
    if (id != null && '${id['r'] ?? ''}' != 'member') { say('ده كارت أدمن، مش بيدخل', bad: true); return; }
    final tok = cardToken(raw);
    if (tok == null) { say('الكود ده مش كارت', bad: true); return; }
    setState(() => busy = true);
    /* the card is read: the line says so on the spot, instead of a spinner with nothing under it
       while the network answers. The green frame waits for a real sign-in. */
    say('قريت الكارت، بندخلك…');
    final e = await loginWithToken(tok);
    if (e == null) {
      if (mounted) setState(() => done = true);
      say('تم الدخول');
      await controller?.stop();
      /* the card is read and the session is in: the screen leaves at once instead of holding a
         spinner for another half second */
      await Future.delayed(const Duration(milliseconds: 120));
      if (mounted) Navigator.of(context).pop(true);
    } else {
      say(e, bad: true);
      await Future.delayed(const Duration(milliseconds: 1200));
      if (mounted) setState(() { busy = false; done = false; });
    }
  }

  Future<void> fromImage() async {
    final c = controller;
    if (c == null || busy) return;
    final f = await ImagePicker().pickImage(source: ImageSource.gallery);
    if (f == null) return;
    say('بنقرا الصورة…');
    try {
      final cap = await c.analyzeImage(f.path);
      String? v;
      for (final b in cap?.barcodes ?? <Barcode>[]) { if ((b.rawValue ?? '').isNotEmpty) { v = b.rawValue; break; } }
      if (v == null) { say('مش لاقي كود QR في الصورة', bad: true); return; }
      await handle(v);
    } catch (_) {
      say('مش لاقي كود QR في الصورة', bad: true);
    }
  }

  @override
  void dispose() { line.dispose(); pulse.dispose(); controller?.dispose(); super.dispose(); }

  Widget corner(Alignment al, {required bool top, required bool right}) => Positioned(
        top: top ? 18 : null, bottom: top ? null : 18, right: right ? 18 : null, left: right ? null : 18,
        child: FadeTransition(
          opacity: Tween(begin: .55, end: 1.0).animate(pulse),
          child: Container(
            width: 42, height: 42,
            decoration: BoxDecoration(
              border: Border(
                top: top ? const BorderSide(color: Color(0xFFF8ECD0), width: 4) : BorderSide.none,
                bottom: top ? BorderSide.none : const BorderSide(color: Color(0xFFF8ECD0), width: 4),
                right: right ? const BorderSide(color: Color(0xFFF8ECD0), width: 4) : BorderSide.none,
                left: right ? BorderSide.none : const BorderSide(color: Color(0xFFF8ECD0), width: 4),
              ),
              borderRadius: BorderRadius.only(
                topRight: Radius.circular(top && right ? 14 : 0), topLeft: Radius.circular(top && !right ? 14 : 0),
                bottomRight: Radius.circular(!top && right ? 14 : 0), bottomLeft: Radius.circular(!top && !right ? 14 : 0)),
            ),
          ),
        ),
      );

  @override
  Widget build(BuildContext c) {
    final mq = MediaQuery.of(c);
    final side = (mq.size.width * .68).clamp(0.0, 248.0).toDouble();
    final t = Site.of(c);

    /* the frame takes the shape of the camera stream itself. A square frame over a 4:3 stream cuts
       a quarter of the picture away, top and bottom, and that is what "the reader is wrong in the
       length" was: the card's ends never fit in the box.

       It may only take what is left on the screen. Everything except the frame is a fixed height
       (header 40, gap 48, gap 14, message ~20, gap 40, upload 56, gap 14, name link ~33 = 271),
       the page adds 12 + 18 of padding, and the safe areas come off the screen first. On a 360x640
       phone with 48 of insets that leaves 291 for the frame instead of the 326 a full 3:4 wants, so
       the frame gives up height rather than the page giving up its last link, and the picture is
       covered, never stretched. Anything tighter than that scrolls: the body is a scroll view, so
       nothing is clipped on a screen shorter than this arithmetic assumes. */
    const underFrame = 271.0, pagePadding = 30.0;
    final free = mq.size.height - mq.padding.top - mq.padding.bottom - underFrame - pagePadding;
    final room = free.clamp(side, side * 1.6).toDouble();

    Widget frame(double h) => AnimatedContainer(
          duration: const Duration(milliseconds: 400),
          width: side, height: h,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(30),
            boxShadow: [if (done) const BoxShadow(color: Color(0xFF6FBF73), spreadRadius: 3), const BoxShadow(color: Color(0x472D2563), blurRadius: 40, offset: Offset(0, 18))],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(30),
            child: Stack(children: [
              Positioned.fill(child: Container(decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topRight, end: Alignment.bottomLeft, colors: [Color(0xFF3A2F7A), Color(0xFF1D1745)])))),
              Positioned.fill(
                child: widget.fakeCamera ??
                    MobileScanner(controller: controller!, fit: BoxFit.cover, onDetect: (cap) {
                      for (final b in cap.barcodes) {
                        final v = b.rawValue;
                        if (v != null && v.isNotEmpty) { handle(v); break; }
                      }
                    }),
              ),
              corner(Alignment.topRight, top: true, right: true),
              corner(Alignment.topLeft, top: true, right: false),
              corner(Alignment.bottomRight, top: false, right: true),
              corner(Alignment.bottomLeft, top: false, right: false),
              AnimatedBuilder(
                animation: line,
                builder: (_, __) => Positioned(
                  left: 24, right: 24, top: h * (.15 + .67 * Curves.easeInOut.transform(line.value)),
                  child: Container(height: 3, decoration: BoxDecoration(borderRadius: BorderRadius.circular(3), color: const Color(0xFFF8ECD0), boxShadow: const [BoxShadow(color: Color(0xFFF8ECD0), blurRadius: 18)])),
                ),
              ),
            ]),
          ),
        );

    /* the scanner reports the shape of the stream it hands over; the golden harness has no camera,
       so it uses the shape a 4:3 phone camera gives */
    Widget sized() {
      final ctl = controller;
      if (ctl == null) return frame((side * 4 / 3).clamp(side, room).toDouble());
      return ValueListenableBuilder<MobileScannerState>(
        valueListenable: ctl,
        builder: (_, s, __) {
          final w = s.size.width, hh = s.size.height;
          final ar = (w > 0 && hh > 0) ? hh / w : 4 / 3;
          return frame((side * ar).clamp(side, room).toDouble());
        },
      );
    }

    return Scaffold(
        backgroundColor: Colors.transparent,
        body: Container(
          child: SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 18),
              child: Column(children: [
                Row(children: [
                  GestureDetector(onTap: () => Navigator.pop(c), child: Container(width: 40, height: 40, decoration: BoxDecoration(shape: BoxShape.circle, color: t.dark ? const Color(0x12FFFFFF) : const Color(0xBFFFFFFF), border: Border.all(color: t.line)), child: Icon(Icons.arrow_back, color: t.navy, size: 20))),
                  Expanded(child: Center(child: Text('امسح الكارت', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: t.heading)))),
                  const SizedBox(width: 40),
                ]),
                const SizedBox(height: 48),
                sized(),
                const SizedBox(height: 14),
                Text(msg, textAlign: TextAlign.center, style: TextStyle(fontSize: 14.5, fontWeight: err ? FontWeight.w700 : FontWeight.w400, color: err ? const Color(0xFFE5645A) : t.muted)),
                const SizedBox(height: 40),
                GestureDetector(
                  onTap: fromImage,
                  child: Container(
                    height: 56, width: double.infinity, alignment: Alignment.center,
                    decoration: BoxDecoration(borderRadius: BorderRadius.circular(18), color: t.dark ? const Color(0x0FFFFFFF) : const Color(0xD9FFFFFF), border: Border.all(color: t.line, width: 1.5), boxShadow: const [BoxShadow(color: Color(0x142D2563), blurRadius: 16, offset: Offset(0, 6))]),
                    child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                      Icon(Icons.image_outlined, color: t.navy, size: 20),
                      const SizedBox(width: 8),
                      Text('ارفع صورة QR من المعرض', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: t.navy)),
                    ]),
                  ),
                ),
                const SizedBox(height: 14),
                GestureDetector(onTap: () => Navigator.pop(c), child: Padding(padding: const EdgeInsets.all(6), child: Text('دخول بالاسم', style: TextStyle(color: t.navy, fontWeight: FontWeight.w700, fontSize: 15)))),
              ]),
            ),
          ),
        ),
      );
  }
}

/// error text shared with the name login
String loginErrText(String code) {
  switch (code) {
    case 'wrong-password':
    case 'invalid-credential':
    case 'invalid-login-credentials':
      return 'كلمة السر غلط';
    case 'user-not-found':
      return 'الاسم ده مش موجود';
    case 'too-many-requests':
      return 'محاولات كتير، استنى شوية وجرب';
    case 'network-request-failed':
      return 'النت واقع، جرب تاني';
  }
  return 'مش قادر أدخلك، جرب تاني';
}
