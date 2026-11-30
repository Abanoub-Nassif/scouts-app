import 'dart:async';
import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:crypto/crypto.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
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
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(statusBarColor: Colors.transparent, statusBarIconBrightness: Brightness.dark, statusBarBrightness: Brightness.light, systemNavigationBarColor: Colors.transparent, systemNavigationBarIconBrightness: Brightness.dark, systemNavigationBarDividerColor: Colors.transparent, systemNavigationBarContrastEnforced: false));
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


/// "Made with ❤ by Abanoub Nassif", same footer the site puts at the bottom of every screen
class MadeBy extends StatefulWidget {
  const MadeBy({super.key});
  @override
  State<MadeBy> createState() => _MadeByState();
}

class _MadeByState extends State<MadeBy> with SingleTickerProviderStateMixin {
  late final AnimationController beat = AnimationController(vsync: this, duration: const Duration(milliseconds: 2600))..repeat();
  @override
  void dispose() { beat.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext c) {
    if (MediaQuery.of(c).viewInsets.bottom > 0) return const SizedBox.shrink();
    const st = TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: muted, letterSpacing: .2);
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Opacity(
        opacity: .85,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(0, 10, 0, 4),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            const Text('Made with ', style: st),
            ScaleTransition(
              scale: TweenSequence<double>([
                TweenSequenceItem(tween: Tween(begin: 1.0, end: 1.22), weight: 10),
                TweenSequenceItem(tween: Tween(begin: 1.22, end: 1.0), weight: 10),
                TweenSequenceItem(tween: Tween(begin: 1.0, end: 1.14), weight: 10),
                TweenSequenceItem(tween: Tween(begin: 1.14, end: 1.0), weight: 10),
                TweenSequenceItem(tween: ConstantTween(1.0), weight: 60),
              ]).animate(beat),
              child: const Icon(Icons.favorite, size: 13, color: Color(0xFFE5484D)),
            ),
            const Text(' by ', style: st),
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => launchUrl(Uri.parse('https://github.com/Abanoub-Nassif'), mode: LaunchMode.externalApplication),
              child: const Padding(padding: EdgeInsets.symmetric(vertical: 6), child: Text('Abanoub Nassif', style: st)),
            ),
          ]),
        ),
      ),
    );
  }
}

/// scrolling page whose footer sits at the bottom of the screen when the content is short, after the content when it is long
class PageScroll extends StatelessWidget {
  final List<Widget> children;
  const PageScroll({super.key, required this.children});
  @override
  Widget build(BuildContext c) => CustomScrollView(slivers: [
        SliverList(delegate: SliverChildListDelegate(children)),
        const SliverFillRemaining(hasScrollBody: false, child: Align(alignment: Alignment.bottomCenter, child: MadeBy())),
      ]);
}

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
                const MadeBy(),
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
                  GestureDetector(onTap: () => Navigator.pop(c), child: Container(width: 40, height: 40, decoration: BoxDecoration(color: const Color(0xD9FFFFFF), borderRadius: BorderRadius.circular(14)), child: const Icon(Icons.arrow_back, color: navy, size: 20))),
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
                const MadeBy(),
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
  static const tabs = [['الرئيسية'], ['الأخبار'], ['المكتبة'], ['حسابي']];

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
      backgroundColor: const Color(0xFFEFD9AB),
      body: Container(
        decoration: bgDeco(),
        child: Column(children: [
         Expanded(child: SafeArea(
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
                Text(tabs[i][0], style: const TextStyle(fontSize: 27, fontWeight: FontWeight.w800, color: navy)),
                const SizedBox(height: 6),
                Expanded(child: HomeTab(data, (k) => setState(() => i = k))),
              ] else if (i == 1) ...[
                Text(tabs[i][0], style: const TextStyle(fontSize: 27, fontWeight: FontWeight.w800, color: navy)),
                const SizedBox(height: 6),
                Expanded(child: NewsTab(data)),
              ] else if (i == 2) ...[
                Text(tabs[i][0], style: const TextStyle(fontSize: 27, fontWeight: FontWeight.w800, color: navy)),
                const SizedBox(height: 6),
                Expanded(child: LibraryTab(data)),
              ] else ...[
                Text(tabs[i][0], style: const TextStyle(fontSize: 27, fontWeight: FontWeight.w800, color: navy)),
                const SizedBox(height: 6),
                Expanded(child: ProfileTab(data, logout)),
              ],
            ]),
          ),
        )),
         NavBar(index: i, onTap: (k) => setState(() => i = k)),
        ]),
      ),
    );
  }
}


/// Bottom navigation, same look as the site: white rounded bar, a tinted rounded pill behind the active tab that slides.
class NavBar extends StatelessWidget {
  final int index;
  final void Function(int) onTap;
  const NavBar({super.key, required this.index, required this.onTap});
  static const labels = ['الرئيسية', 'الأخبار', 'المكتبة', 'حسابي'];
  @override
  Widget build(BuildContext c) {
    final ts = MediaQuery.textScalerOf(c).clamp(maxScaleFactor: 1.15);
    return Container(
      margin: EdgeInsets.fromLTRB(14, 6, 14, 12 + MediaQuery.paddingOf(c).bottom),
      height: 66,
      child: CustomPaint(
        painter: SoftBox(24, color: const Color(0xE6FFFFFF), shadows: const [Shadow(color: Color(0x2E2D2563), blurRadius: 34, offset: Offset(0, 14)), Shadow(color: Color(0x142D2563), blurRadius: 8, offset: Offset(0, 2))]),
        child: _inner(ts),
      ),
    );
  }

  Widget _inner(TextScaler ts) {
    return Padding(
      padding: const EdgeInsets.all(6),
      child: Stack(children: [
        AnimatedAlign(
          duration: const Duration(milliseconds: 340),
          curve: Curves.easeOutCubic,
          alignment: AlignmentDirectional(-1 + 2 * index / 3, 0),
          child: FractionallySizedBox(
            widthFactor: .25,
            heightFactor: 1,
            child: CustomPaint(
              painter: SoftBox(18,
                  gradient: const LinearGradient(begin: Alignment.topRight, end: Alignment.bottomLeft, colors: [Color(0x2E4A3D99), Color(0x174A3D99)]),
                  border: const Color(0x1A4A3D99),
                  shadows: const [Shadow(color: Color(0x334A3D99), blurRadius: 16, offset: Offset(0, 5))]),
            ),
          ),
        ),
        Row(children: [
          for (var k = 0; k < 4; k++)
            Expanded(
              child: Semantics(
                button: true,
                selected: k == index,
                label: labels[k],
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => onTap(k),
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                    SizedBox(width: 22, height: 22, child: CustomPaint(painter: NavIcon(k, k == index ? navy2 : muted))),
                    const SizedBox(height: 3),
                    Text(labels[k], maxLines: 1, textScaler: ts, style: TextStyle(fontSize: 12, fontWeight: k == index ? FontWeight.w800 : FontWeight.w500, color: k == index ? navy2 : muted)),
                  ]),
                ),
              ),
            ),
        ]),
      ]),
    );
  }
}

/// The site's four tab icons (24x24 stroked paths), drawn natively.
class NavIcon extends CustomPainter {
  final int k;
  final Color color;
  NavIcon(this.k, this.color);
  @override
  void paint(Canvas canvas, Size size) {
    final sc = size.width / 24;
    canvas.scale(sc);
    final p = Paint()..color = color..style = PaintingStyle.stroke..strokeWidth = 2..strokeCap = StrokeCap.round..strokeJoin = StrokeJoin.round;
    final path = Path();
    switch (k) {
      case 0:
        path..moveTo(3, 11)..lineTo(12, 3)..lineTo(21, 11)..moveTo(5, 10)..lineTo(5, 20)..lineTo(19, 20)..lineTo(19, 10);
      case 1:
        path..moveTo(4, 5)..lineTo(18, 5)..lineTo(18, 19)..lineTo(6, 19)..arcToPoint(const Offset(4, 17), radius: const Radius.circular(2), clockwise: true)..close()
          ..moveTo(8, 9)..lineTo(14, 9)..moveTo(8, 13)..lineTo(14, 13);
      case 2:
        path..moveTo(4, 5)..lineTo(9, 5)..lineTo(9, 20)..lineTo(4, 20)..close()
          ..moveTo(11, 5)..lineTo(16, 5)..lineTo(16, 20)..lineTo(11, 20)..close()
          ..moveTo(18, 6)..lineTo(21, 7)..lineTo(17, 20)..lineTo(14, 19);
      default:
        path..addOval(Rect.fromCircle(center: const Offset(12, 8), radius: 4))
          ..moveTo(4, 21)..cubicTo(4, 17, 8, 15, 12, 15)..cubicTo(16, 15, 20, 17, 20, 21);
    }
    canvas.drawPath(path, p);
  }

  @override
  bool shouldRepaint(NavIcon o) => o.k != k || o.color != color;
}


/// A rounded box whose shadow is drawn only outside the shape, like CSS box-shadow, so a translucent fill stays light.
class SoftBox extends CustomPainter {
  final double radius;
  final Color? color;
  final Gradient? gradient;
  final Color? border;
  final List<Shadow> shadows;
  SoftBox(this.radius, {this.color, this.gradient, this.border, this.shadows = const []});
  @override
  void paint(Canvas canvas, Size size) {
    final rr = RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(radius));
    final outside = Path.combine(PathOperation.difference, Path()..addRect(Rect.fromLTWH(-200, -200, size.width + 400, size.height + 400)), Path()..addRRect(rr));
    canvas.save();
    canvas.clipPath(outside);
    for (final sh in shadows) {
      canvas.drawRRect(rr.shift(sh.offset), Paint()..color = sh.color..maskFilter = MaskFilter.blur(BlurStyle.normal, sh.blurRadius / 2));
    }
    canvas.restore();
    final fill = Paint();
    if (gradient != null) { fill.shader = gradient!.createShader(Offset.zero & size); } else { fill.color = color ?? Colors.transparent; }
    canvas.drawRRect(rr, fill);
    if (border != null) canvas.drawRRect(rr.deflate(.5), Paint()..style = PaintingStyle.stroke..strokeWidth = 1..color = border!);
  }

  @override
  bool shouldRepaint(SoftBox o) => false;
}
