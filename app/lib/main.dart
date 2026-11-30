import 'dart:async';
import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:crypto/crypto.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'data.dart';
import 'qr.dart';
import 'netnote.dart';
import 'screens.dart';

const navy = Color(0xFF2D2563), navy2 = Color(0xFF4A3D99), ink = Color(0xFF1C2A44), muted = Color(0xFF5B6274), gold = Color(0xFFC9A24A);
// Android-restricted key (package com.marmina.scouts + release cert); the web key is referrer-restricted.
const fbOptions = FirebaseOptions(
  apiKey: 'AIzaSyCoXWvSRw0iyf5ISCgiJCpcWYd21T8f6pQ',
  appId: '1:754860431875:web:db16620e0d143d38c20c36',
  messagingSenderId: '754860431875',
  projectId: 'scouts-marmina',
  storageBucket: 'scouts-marmina.firebasestorage.app',
);

String nameKey(String n) => n.trim().replaceAll(RegExp(r'\s+'), ' ');
String loginKey(String n) => sha256.convert(utf8.encode(nameKey(n))).toString();

/// Persistent login: the member doc is cached locally so the app opens straight into the account;
/// Firebase Auth keeps the session itself, the cache is verified in the background.
Map<String, dynamic>? cachedMe;
Object? _enc(Object? o) => o is Timestamp ? o.millisecondsSinceEpoch : o.toString();
Future<void> saveSess(String uid, Map<String, dynamic> me) async {
  try { (await SharedPreferences.getInstance()).setString('sess_me', jsonEncode({'uid': uid, 'me': {for (final k in const ['n', 's', 'g', 'r', 'code', 'photo']) k: me[k]}}, toEncodable: _enc)); } catch (_) {}
}
Future<void> wipeSess() async {
  try {
    final p = await SharedPreferences.getInstance();
    for (final k in p.getKeys().where((k) => k.startsWith('sess_')).toList()) { await p.remove(k); }
  } catch (_) {}
  cachedMe = null;
  // Firestore's on-disk cache can only be cleared before Firestore starts: do it at the next launch
  try { (await SharedPreferences.getInstance()).setBool('clr_cache', true); } catch (_) {}
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: fbOptions);
  try {
    final pr = await SharedPreferences.getInstance();
    if (pr.getBool('clr_cache') == true && FirebaseAuth.instance.currentUser == null) {
      await FirebaseFirestore.instance.clearPersistence();
      await pr.remove('clr_cache');
    }
  } catch (_) {}
  try {
    final raw = (await SharedPreferences.getInstance()).getString('sess_me');
    final u = FirebaseAuth.instance.currentUser;
    if (raw != null && u != null) {
      final j = jsonDecode(raw) as Map<String, dynamic>;
      if (j['uid'] == u.uid) cachedMe = Map<String, dynamic>.from(j['me'] as Map);
    }
  } catch (_) {}
  runApp(const ScoutsApp());
}

class ScoutsApp extends StatelessWidget {
  const ScoutsApp({super.key});
  @override
  Widget build(BuildContext c) => MaterialApp(
        debugShowCheckedModeBanner: false,
        title: 'كشافة مارمينا وأبي سيفين',
        locale: const Locale('ar'),
        supportedLocales: const [Locale('ar')],
        localizationsDelegates: const [GlobalMaterialLocalizations.delegate, GlobalWidgetsLocalizations.delegate, GlobalCupertinoLocalizations.delegate],
        theme: ThemeData(fontFamily: 'Kufi', colorScheme: ColorScheme.fromSeed(seedColor: navy), useMaterial3: true),
        builder: (context, child) => NetNotice(child: child ?? const SizedBox.shrink()),
        home: const Gate(),
      );
}

void appToast(BuildContext context, String m, [bool err = false]) {
  final msg = ScaffoldMessenger.of(context);
  msg.hideCurrentSnackBar();
  msg.showSnackBar(SnackBar(
    behavior: SnackBarBehavior.floating,
    backgroundColor: err ? const Color(0xFFB3261E) : const Color(0xFF1F7A45),
    elevation: 6,
    margin: const EdgeInsets.fromLTRB(16, 0, 16, 24),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    duration: Duration(milliseconds: err ? 4000 : 3200),
    content: Row(children: [
      Icon(err ? Icons.error_outline_rounded : Icons.check_circle_outline_rounded, color: Colors.white, size: 22),
      const SizedBox(width: 10),
      Expanded(child: Text(m, style: const TextStyle(color: Colors.white, fontSize: 15.5, fontWeight: FontWeight.w800, height: 1.4))),
    ]),
  ));
}

BoxDecoration bgDeco() => const BoxDecoration(
    gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFFFAF0), Color(0xFFF7EAD0), Color(0xFFEFD9AB)], stops: [0, .45, 1]));

/// Splash holds until auth state + (if signed in) the member doc are read.
class Gate extends StatefulWidget {
  const Gate({super.key});
  @override
  State<Gate> createState() => _GateState();
}

class _GateState extends State<Gate> {
  bool ready = false;
  User? user;
  Map<String, dynamic>? me;
  String notice = '';
  StreamSubscription? sub;

  @override
  void initState() {
    super.initState();
    final t0 = DateTime.now();
    if (cachedMe != null && FirebaseAuth.instance.currentUser != null) {
      user = FirebaseAuth.instance.currentUser; me = cachedMe; ready = true; // instant open from the saved session
    }
    sub = FirebaseAuth.instance.authStateChanges().listen((u) async {
      Map<String, dynamic>? d;
      var note = '';
      var who = u;
      if (u != null) {
        final r = await _loadMe(u);
        if (r is Map<String, dynamic>) {
          d = r;
        } else if (ready && me != null && (r as String).startsWith('مشكلة')) {
          return; // offline or flaky: keep the cached session, verify next time
        } else {
          // missing member doc or an unreadable one: drop the session like the site does
          note = r as String;
          await wipeSess();
          try { await FirebaseAuth.instance.signOut(); } catch (_) {}
          who = null;
        }
      }
      if (u == null) { await wipeSess(); }
      else if (d != null) { cachedMe = d; saveSess(u.uid, d); }
      final wait = ready ? 0 : 900 - DateTime.now().difference(t0).inMilliseconds;
      if (wait > 0) await Future.delayed(Duration(milliseconds: wait));
      if (mounted) setState(() { user = who; me = d; notice = note; ready = true; });
    });
  }

  /// one retry after a token refresh, per the account-isolation rule.
  Future<Object> _loadMe(User u) async {
    for (var i = 0; i < 2; i++) {
      try {
        final snap = await FirebaseFirestore.instance.collection('members').doc(u.uid).get();
        if (!snap.exists) return 'الحساب مش متسجل كعضو';
        return snap.data() ?? <String, dynamic>{};
      } catch (_) {
        if (i == 0) { try { await u.getIdToken(true); } catch (_) {} }
      }
    }
    return 'مشكلة في النت، جرب تاني';
  }

  @override
  void dispose() { sub?.cancel(); super.dispose(); }

  @override
  Widget build(BuildContext c) {
    Widget child;
    if (!ready) child = const Splash(key: ValueKey('s'));
    else if (user == null) child = LoginHome(key: const ValueKey('l'), notice: notice);
    else child = Shell(key: const ValueKey('h'), me: me ?? {});
    return AnimatedSwitcher(duration: const Duration(milliseconds: 450), child: child);
  }
}

class Splash extends StatelessWidget {
  const Splash({super.key});
  @override
  Widget build(BuildContext c) => Scaffold(
        body: Container(
          decoration: bgDeco(),
          alignment: Alignment.center,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Image.asset('assets/icons/logo-emblem-512.webp', width: 190, height: 190),
            const SizedBox(height: 18),
            const Text('كشافة مارمينا وأبي سيفين', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: navy)),
            const SizedBox(height: 4),
            const Text('شبرا الخيمة', style: TextStyle(fontSize: 14, color: muted)),
            const SizedBox(height: 22),
            const SizedBox(width: 90, child: LinearProgressIndicator(minHeight: 3, color: navy2, backgroundColor: Color(0x1A2D2563))),
          ]),
        ),
      );
}

class Brand extends StatelessWidget {
  const Brand({super.key});
  @override
  Widget build(BuildContext c) => Row(children: [
        Image.asset('assets/icons/logo-emblem-512.webp', width: 58, height: 58),
        const SizedBox(width: 12),
        const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('كشافة مارمينا وأبي سيفين', maxLines: 2, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: navy)),
          Text('شبرا الخيمة', style: TextStyle(fontSize: 13, color: muted)),
        ])),
      ]);
}

class PriBtn extends StatelessWidget {
  final String text; final VoidCallback? onTap; final bool sec; final bool busy;
  const PriBtn(this.text, this.onTap, {super.key, this.sec = false, this.busy = false});
  @override
  Widget build(BuildContext c) => GestureDetector(
        onTap: busy ? null : onTap,
        child: Container(
          height: 56, width: double.infinity, alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            gradient: sec ? null : const LinearGradient(begin: Alignment.topRight, end: Alignment.bottomLeft, colors: [navy2, navy]),
            color: sec ? const Color(0xFFEDEAF7) : null,
            border: sec ? Border.all(color: const Color(0x592D2563), width: 1.5) : null,
            boxShadow: sec ? null : const [BoxShadow(color: Color(0x3D2D2563), blurRadius: 24, offset: Offset(0, 12))],
          ),
          child: busy
              ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white))
              : Text(text, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: sec ? navy : Colors.white)),
        ),
      );
}

class LoginHome extends StatelessWidget {
  final String notice;
  const LoginHome({super.key, this.notice = ''});
  @override
  Widget build(BuildContext c) => Scaffold(
        body: Container(
          decoration: bgDeco(),
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                const Brand(),
                const Spacer(),
                if (notice.isNotEmpty) ...[
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    decoration: BoxDecoration(color: const Color(0x1AC9A24A), borderRadius: BorderRadius.circular(14), border: Border.all(color: const Color(0x33C9A24A))),
                    child: Text(notice, textAlign: TextAlign.center, style: const TextStyle(fontSize: 14, color: ink)),
                  ),
                  const SizedBox(height: 14),
                ],
                const Text('تسجيل دخول', textAlign: TextAlign.center, style: TextStyle(fontSize: 36, fontWeight: FontWeight.w900, color: navy)),
                const SizedBox(height: 22),
                PriBtn('امسح الكارت', () => Navigator.of(c).push(MaterialPageRoute(builder: (_) => const QrScanPage()))),
                const SizedBox(height: 12),
                PriBtn('دخول بالاسم', () => Navigator.of(c).push(MaterialPageRoute(builder: (_) => const NameLogin())), sec: true),
                const Spacer(),
              ]),
            ),
          ),
        ),
      );
}

class NameLogin extends StatefulWidget {
  const NameLogin({super.key});
  @override
  State<NameLogin> createState() => _NameLoginState();
}

class _NameLoginState extends State<NameLogin> {
  final name = TextEditingController(), pass = TextEditingController();
  bool show = false, busy = false;
  void toast(String m, [bool err = false]) => appToast(context, m, err);
  String err(String code) {
    switch (code) {
      case 'wrong-password': case 'invalid-credential': case 'invalid-login-credentials': return 'كلمة السر غلط';
      case 'user-not-found': return 'الاسم ده مش موجود';
      case 'too-many-requests': return 'محاولات كتير، استنى شوية وجرب';
      case 'network-request-failed': return 'النت واقع، جرب تاني';
    }
    return 'مش قادر أدخلك، جرب تاني';
  }

  Future<void> go() async {
    final n = name.text.trim(), p = pass.text.trim();
    if (n.isEmpty || p.isEmpty) { toast('اكتب الاسم وكلمة السر', true); return; }
    setState(() => busy = true);
    try {
      final l = await FirebaseFirestore.instance.collection('logins').doc(loginKey(n)).get();
      if (!l.exists) { toast('الاسم ده مش موجود، كلم الأدمن', true); return; }
      await FirebaseAuth.instance.signInWithEmailAndPassword(email: l.data()!['e'], password: p);
      if (mounted) Navigator.of(context).popUntil((r) => r.isFirst);
    } on FirebaseAuthException catch (e) {
      toast(err(e.code), true);
    } catch (_) {
      toast('مش قادر أدخلك، جرب تاني', true);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Widget field(String label, TextEditingController ctl, {bool pw = false}) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: navy)),
        const SizedBox(height: 6),
        Container(
          height: 54, padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(color: const Color(0xEBFFFFFF), borderRadius: BorderRadius.circular(16), border: Border.all(color: const Color(0x1A2D2563), width: 1.5)),
          child: Row(children: [
            Expanded(child: TextField(controller: ctl, obscureText: pw && !show, decoration: InputDecoration(border: InputBorder.none, hintText: label, hintStyle: const TextStyle(color: muted, fontSize: 14)), style: const TextStyle(fontSize: 15, color: ink))),
            if (pw) GestureDetector(onTap: () => setState(() => show = !show), child: Icon(show ? Icons.visibility_off_outlined : Icons.visibility_outlined, color: navy.withOpacity(.6), size: 20)),
          ]),
        ),
      ]);

  @override
  Widget build(BuildContext c) => Scaffold(
        body: Container(
          decoration: bgDeco(),
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
              child: Column(children: [
                Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                  GestureDetector(onTap: () => Navigator.pop(c), child: Container(width: 40, height: 40, decoration: BoxDecoration(color: const Color(0xD9FFFFFF), borderRadius: BorderRadius.circular(14)), child: const Icon(Icons.arrow_forward, color: navy, size: 20))),
                  const Text('دخول', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: navy)),
                  const SizedBox(width: 40),
                ]),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(color: const Color(0xC7FFFFFF), borderRadius: BorderRadius.circular(22), boxShadow: const [BoxShadow(color: Color(0x1A785A1E), blurRadius: 26, offset: Offset(0, 10))]),
                  child: Column(children: [
                    field('الاسم', name), const SizedBox(height: 12),
                    field('كلمة السر', pass, pw: true), const SizedBox(height: 12),
                    PriBtn('دخول', go, busy: busy),
                  ]),
                ),
                const Spacer(),
              ]),
            ),
          ),
        ),
      );
}

class Shell extends StatefulWidget {
  final Map<String, dynamic> me;
  final AppData? preset;
  const Shell({super.key, required this.me, this.preset});
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int i = 0;
  late final AppData data = widget.preset ?? AppData();
  static const tabs = [
    ['الرئيسية', Icons.home_outlined],
    ['الأخبار', Icons.newspaper_outlined],
    ['المكتبة', Icons.menu_book_outlined],
    ['حسابي', Icons.person_outline],
  ];

  @override
  void initState() {
    super.initState();
    data.addListener(_tick);
    if (widget.preset == null) data.load(widget.me);
  }

  void _tick() { if (mounted) setState(() {}); }

  @override
  void dispose() { data.removeListener(_tick); data.dispose(); super.dispose(); }

  void logout() {
    data.stop();
    FirebaseAuth.instance.signOut().then((_) => wipeSess());
  }

  @override
  Widget build(BuildContext c) {
    final n = (data.me['n'] ?? '') as String;
    final photo = (data.me['photo'] ?? '') as String;
    return Scaffold(
      body: Container(
        decoration: bgDeco(),
        child: SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('أهلاً', style: TextStyle(fontSize: 14, color: muted)),
                  Text(n, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: navy)),
                ]),
                CircleAvatar(
                  radius: 22,
                  backgroundColor: navy,
                  backgroundImage: photo.isNotEmpty ? NetworkImage(photo) : null,
                  child: photo.isEmpty ? Text(n.isEmpty ? '' : n.characters.first, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800)) : null,
                ),
              ]),
              const SizedBox(height: 8),
              Tag('مرحلة ${data.stageLabel(data.stageKey)}'),
              const SizedBox(height: 6),
              if (i == 0) ...[
                Text(tabs[i][0] as String, style: const TextStyle(fontSize: 27, fontWeight: FontWeight.w800, color: navy)),
                const SizedBox(height: 6),
                Expanded(child: HomeTab(data, (k) => setState(() => i = k))),
              ] else if (i == 1) ...[
                Text(tabs[i][0] as String, style: const TextStyle(fontSize: 27, fontWeight: FontWeight.w800, color: navy)),
                const SizedBox(height: 6),
                Expanded(child: NewsTab(data)),
              ] else if (i == 2) ...[
                Text(tabs[i][0] as String, style: const TextStyle(fontSize: 27, fontWeight: FontWeight.w800, color: navy)),
                const SizedBox(height: 6),
                Expanded(child: LibraryTab(data)),
              ] else ...[
                Text(tabs[i][0] as String, style: const TextStyle(fontSize: 27, fontWeight: FontWeight.w800, color: navy)),
                const SizedBox(height: 6),
                Expanded(child: ProfileTab(data, logout)),
              ],
            ]),
          ),
        ),
      ),
      bottomNavigationBar: Container(
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 14), height: 66,
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(24), boxShadow: const [BoxShadow(color: Color(0x262D2563), blurRadius: 24, offset: Offset(0, 8))]),
        child: Row(children: [
          for (var k = 0; k < tabs.length; k++)
            Expanded(child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => setState(() => i = k),
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                Icon(tabs[k][1] as IconData, color: k == i ? navy : muted, size: 24),
                Text(tabs[k][0] as String, maxLines: 1, textScaler: MediaQuery.textScalerOf(c).clamp(maxScaleFactor: 1.15), style: TextStyle(fontSize: 13, fontWeight: k == i ? FontWeight.w800 : FontWeight.w500, color: k == i ? navy : muted)),
              ]),
            )),
        ]),
      ),
    );
  }
}
