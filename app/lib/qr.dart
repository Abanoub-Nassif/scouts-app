import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'main.dart' show navy, muted, bgDeco;

String? cardToken(String? text) {
  final t = (text ?? '').trim();
  final m = RegExp(r'[?&#]q=([A-Za-z0-9]{24})(?![A-Za-z0-9])').firstMatch(t);
  if (m != null) return m.group(1);
  if (RegExp(r'^[A-Za-z0-9]{24}$').hasMatch(t)) return t;
  return null;
}

/// the card carries a token; the token document holds the credentials
Future<String?> loginWithToken(String token) async {
  try {
    final q = await FirebaseFirestore.instance.collection('qr').doc(token).get();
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
  const QrScanPage({super.key});
  @override
  State<QrScanPage> createState() => _QrScanPageState();
}

class _QrScanPageState extends State<QrScanPage> {
  final controller = MobileScannerController(detectionSpeed: DetectionSpeed.noDuplicates, facing: CameraFacing.back);
  String msg = 'بيدور على الكود…';
  bool busy = false;
  bool err = false;

  void say(String t, {bool bad = false}) {
    if (mounted) setState(() { msg = t; err = bad; });
  }

  Future<void> handle(String? raw) async {
    if (busy) return;
    final tok = cardToken(raw);
    if (tok == null) { say('الكود ده مش كارت', bad: true); return; }
    setState(() => busy = true);
    say('بندخلك…');
    final e = await loginWithToken(tok);
    if (e == null) {
      await controller.stop();
      if (mounted) Navigator.of(context).pop(true);
    } else {
      say(e, bad: true);
      setState(() => busy = false);
    }
  }

  @override
  void dispose() { controller.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext c) => Scaffold(
        body: Container(
          decoration: bgDeco(),
          child: SafeArea(
            child: Column(children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                child: Row(children: [
                  GestureDetector(onTap: () => Navigator.pop(c), child: Container(width: 40, height: 40, decoration: BoxDecoration(color: const Color(0xD9FFFFFF), borderRadius: BorderRadius.circular(14)), child: const Icon(Icons.arrow_forward, color: navy, size: 20))),
                  const SizedBox(width: 12),
                  const Text('امسح الكارت', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: navy)),
                ]),
              ),
              Expanded(
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: AspectRatio(
                      aspectRatio: 1,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(26),
                        child: Stack(alignment: Alignment.center, children: [
                          MobileScanner(controller: controller, onDetect: (cap) {
                            for (final b in cap.barcodes) {
                              final v = b.rawValue;
                              if (v != null && v.isNotEmpty) { handle(v); break; }
                            }
                          }),
                          IgnorePointer(child: Container(decoration: BoxDecoration(border: Border.all(color: const Color(0x66FFFFFF), width: 3), borderRadius: BorderRadius.circular(26)))),
                        ]),
                      ),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
                child: Column(children: [
                  Text(msg, textAlign: TextAlign.center, style: TextStyle(fontSize: 14, color: err ? const Color(0xFFB3261E) : muted)),
                  const SizedBox(height: 14),
                  TextButton(onPressed: () => Navigator.pop(c), child: const Text('دخول بالاسم', style: TextStyle(color: navy, fontWeight: FontWeight.w700))),
                ]),
              ),
            ]),
          ),
        ),
      );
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
