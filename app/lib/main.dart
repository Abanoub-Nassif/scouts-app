import 'bg_dl.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' show ImageFilter;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:crypto/crypto.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:fvp/fvp.dart' as fvp;
import 'package:shared_preferences/shared_preferences.dart';
import 'data.dart';
import 'qr.dart';
import 'netnote.dart';
import 'screens.dart';
import 'site_tokens.dart';
import 'splash_path.dart';
import 'downloads.dart';

const navy = Color(0xFF2D2563), navy2 = Color(0xFF4A3D99), ink = Color(0xFF1C2A44), muted = Color(0xFF5B6274), gold = Color(0xFFC9A24A);
// Android-restricted key (package com.marmina.scouts + release cert); the web key is referrer-restricted.
const fbOptions = FirebaseOptions(
  apiKey: 'AIzaSyCoXWvSRw0iyf5ISCgiJCpcWYd21T8f6pQ',
  appId: '1:754860431875:web:db16620e0d143d38c20c36',
  messagingSenderId: '754860431875',
  projectId: 'scouts-marmina',
  storageBucket: 'scouts-marmina.firebasestorage.app',
);

final siteTheme = SiteThemeCtl();

String nameKey(String n) => n.trim().replaceAll(RegExp(r'\s+'), ' ');
String loginKey(String n) => sha256.convert(utf8.encode(nameKey(n))).toString();

/// Persistent login: the member doc is cached locally so the app opens straight into the account;
/// Firebase Auth keeps the session itself, the cache is verified in the background.
Map<String, dynamic>? cachedMe;
Object? _enc(Object? o) => o is Timestamp ? o.millisecondsSinceEpoch : o.toString();
Future<void> saveSess(String uid, Map<String, dynamic> me) async {
  try { (await SharedPreferences.getInstance()).setString('sess_me', jsonEncode({'uid': uid, 'me': {for (final k in const ['n', 's', 'g', 'r', 'code', 'photo', 'tok']) k: me[k]}}, toEncodable: _enc)); } catch (_) {}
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

/// mdk's video decoders, in the order to try them. Empty keeps mdk's own order (the phone's
/// hardware decoder first, FFmpeg as its fallback). Naming 'FFmpeg' forces software decoding, which
/// is the one-word answer for a phone whose hardware decoder prepares a clip and paints nothing.
const fvpDecoders = <String>[];

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  /* the player behind video_player: an explicit call, because fvp declares no dart plugin class for
     android. Without it the vendored video_player_android keeps the job */
  if (fvpDecoders.isEmpty) {
    fvp.registerWith();
  } else {
    fvp.registerWith(options: {'video.decoders': fvpDecoders});
  }
  /* portrait only: the layout is built for a tall phone and does not turn */
  await SystemChrome.setPreferredOrientations(const [DeviceOrientation.portraitUp]);
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  SystemChrome.setSystemUIOverlayStyle(overlayFor(true));
  await siteTheme.load();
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
  downloads.init();
  runApp(const ScoutsApp());
  Bg.init();
}

class ScoutsApp extends StatelessWidget {
  const ScoutsApp({super.key});
  @override
  Widget build(BuildContext c) => AnimatedBuilder(
        animation: siteTheme,
        builder: (c, _) {
          final t = siteTheme.t;
          return Site(
            ctl: siteTheme,
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              title: 'كشافة مارمينا وأبي سيفين',
              locale: const Locale('ar'),
              supportedLocales: const [Locale('ar')],
              localizationsDelegates: const [GlobalMaterialLocalizations.delegate, GlobalWidgetsLocalizations.delegate, GlobalCupertinoLocalizations.delegate],
              theme: siteThemeData(t),
              // one full-screen gradient behind every route, so no screen or scroll can show a flat band
              builder: (context, child) => NetNotice(child: SiteBackground(child: child ?? const SizedBox.shrink())),
              home: const Gate(),
            ),
          );
        },
      );
}

/// The app's Material theme for one site theme: the site's colours, letter-spacing zeroed for Arabic,
/// the .msheet dialog look, and text fields (caret, selection, hints) that follow the theme.
ThemeData siteThemeData(SiteTheme t) {
  final dk = t.dark;
  final base = ThemeData(fontFamily: 'Kufi', colorScheme: ColorScheme.fromSeed(seedColor: t.navy, brightness: dk ? Brightness.dark : Brightness.light), useMaterial3: true);
  TextStyle? z(TextStyle? s) => s?.copyWith(letterSpacing: 0.0);
  TextTheme zz(TextTheme th) => th.copyWith(displayLarge: z(th.displayLarge), displayMedium: z(th.displayMedium), displaySmall: z(th.displaySmall), headlineLarge: z(th.headlineLarge), headlineMedium: z(th.headlineMedium), headlineSmall: z(th.headlineSmall), titleLarge: z(th.titleLarge), titleMedium: z(th.titleMedium), titleSmall: z(th.titleSmall), bodyLarge: z(th.bodyLarge), bodyMedium: z(th.bodyMedium), bodySmall: z(th.bodySmall), labelLarge: z(th.labelLarge), labelMedium: z(th.labelMedium), labelSmall: z(th.labelSmall));
  return base.copyWith(
    textTheme: zz(base.textTheme), primaryTextTheme: zz(base.primaryTextTheme),
    // site .msheet look for every AlertDialog
    dialogTheme: DialogTheme(
      backgroundColor: dk ? const Color(0xFF110E26) : const Color(0xFFFFFDF8),
      surfaceTintColor: Colors.transparent,
      elevation: 24,
      shadowColor: dk ? const Color(0xA6000000) : const Color(0x61120C28),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26), side: dk ? const BorderSide(color: Color(0x17FFFFFF)) : BorderSide.none),
      titleTextStyle: TextStyle(fontFamily: 'Kufi', fontSize: 17, fontWeight: FontWeight.w800, color: t.heading, height: 1.5),
      contentTextStyle: TextStyle(fontFamily: 'Kufi', fontSize: 13.5, color: t.muted, height: 1.6),
      insetPadding: const EdgeInsets.all(18),
    ),
    textButtonTheme: TextButtonThemeData(style: TextButton.styleFrom(foregroundColor: t.navy2, textStyle: const TextStyle(fontFamily: 'Kufi', fontSize: 14, fontWeight: FontWeight.w700))),
    // typed text, caret and selection follow the theme: light on dark, dark on light
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: dk ? const Color(0xFF9A8CFF) : const Color(0xFF4A3D99),
      selectionColor: dk ? const Color(0x4D9A8CFF) : const Color(0x334A3D99),
      selectionHandleColor: dk ? const Color(0xFF9A8CFF) : const Color(0xFF4A3D99),
    ),
    // label/hint only: borders stay with each field (the site's fields have no underline)
    inputDecorationTheme: InputDecorationTheme(
      labelStyle: TextStyle(color: t.muted, fontSize: 13),
      hintStyle: TextStyle(color: t.muted),
    ),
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


/// "Made with ❤ by Abanoub Nassif", the same footer the site puts on the account page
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
    final t = Site.of(c);
    // site: .madeby{font-size:10.5px;font-weight:600;opacity:.8;letter-spacing:.2px;padding:10px 0 2px}
    final st = TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600, color: t.muted, letterSpacing: .2);
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Opacity(
        opacity: .8,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(0, 10, 0, 2),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Text('Made with ', style: st),
            ScaleTransition(
              scale: TweenSequence<double>([
                TweenSequenceItem(tween: Tween(begin: 1.0, end: 1.22), weight: 10),
                TweenSequenceItem(tween: Tween(begin: 1.22, end: 1.0), weight: 10),
                TweenSequenceItem(tween: Tween(begin: 1.0, end: 1.14), weight: 10),
                TweenSequenceItem(tween: Tween(begin: 1.14, end: 1.0), weight: 10),
                TweenSequenceItem(tween: ConstantTween(1.0), weight: 60),
              ]).animate(beat),
              // site: .madeby .hb{font-size:12px;filter:drop-shadow(0 1px 2px rgba(229,72,77,.35))}
              child: const Icon(Icons.favorite, size: 12, color: Color(0xFFE5484D), shadows: [Shadow(color: Color(0x59E5484D), offset: Offset(0, 1), blurRadius: 2)]),
            ),
            Text(' by ', style: st),
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => launchUrl(Uri.parse('https://github.com/Abanoub-Nassif'), mode: LaunchMode.externalApplication),
              child: Padding(padding: const EdgeInsets.symmetric(vertical: 6), child: Text('Abanoub Nassif', style: st)),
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
  final double padX;
  /// only the account page carries the MadeBy footer; every other page passes none
  final Widget? footer;
  /// a page with nothing to list hands its empty state here, so it takes the rest of
  /// the screen and sits in the middle instead of hanging under the filters
  final Widget? fill;
  const PageScroll({super.key, required this.children, this.padX = 0, this.footer, this.fill});
  @override
  Widget build(BuildContext c) {
    final bottom = M.tabBottom + M.tabH + 14 + MediaQuery.paddingOf(c).bottom;
    return CustomScrollView(slivers: [
      SliverPadding(padding: EdgeInsets.symmetric(horizontal: padX), sliver: SliverList(delegate: SliverChildListDelegate(children))),
      if (footer != null)
        SliverFillRemaining(hasScrollBody: false, child: Padding(padding: EdgeInsets.only(bottom: bottom), child: Align(alignment: Alignment.bottomCenter, child: footer)))
      else if (fill != null)
        SliverFillRemaining(hasScrollBody: false, child: Padding(padding: EdgeInsets.only(bottom: bottom), child: Center(child: fill)))
      else
        SliverToBoxAdapter(child: SizedBox(height: bottom)),
    ]);
  }
}

/// Splash holds until auth state + (if signed in) the member doc are read.
/// Preview data for ?demo= harness boots, mirrors the shots_test helper; no Firebase involved.
AppData demoShellData(String role) {
  if (Uri.base.queryParameters['dl'] == '1') downloads.ids.addAll(['l1', 'l3']);
  final now = DateTime.now().millisecondsSinceEpoch;
  return AppData.demo(
    {'n': 'مارمينا صابر', 's': 'k', 'g': 'm', 'r': role, 'code': 'SC-1042', 'tok': 'DemoToken0123456789abcde', 'bd': '2012-05-01'},
    [
      Post(id: 'p1', title: 'رحلة المعسكر الصيفي', body: 'التسجيل مفتوح لحد آخر الشهر، ويا ريت كل الأعضاء يجهزوا الأوراق المطلوبة.', by: 'قائد المرحلة', ts: now - 3600000, pin: 1),
      Post(id: 'p2', title: 'اجتماع الجمعة', body: 'اجتماع الكشافة الساعة ٥ العصر في الكنيسة، الزي الكشفي كامل.', media: [Media('image', Uri.base.resolve('img1.png').toString()), Media('image', Uri.base.resolve('img2.png').toString())], by: 'قائد المرحلة', ts: now - 90000000, pin: 1),
      Post(id: 'p3', title: 'نتيجة مسابقة الإشارات', body: 'مبروك لفريق النسور، وشكراً لكل المشاركين.', by: 'قائد المرحلة', ts: now - 400000000),
    ],
    [
      LibItem(id: 'l1', title: 'دليل الإسعافات الأولية', kind: 'pdf', url: Uri.base.resolve('test.pdf').toString(), size: '2.4 MB', pages: 18, pin: 1, col: 1, ts: now),
      LibItem(id: 'l2', title: 'ترنيمة المعسكر', kind: 'audio', dur: '0:30', size: '4 MB', url: Uri.base.resolve('test.wav').toString(), ts: now - 1),
      LibItem(id: 'l3', title: 'فيديو العقد والحبال', kind: 'video', dur: '5:40', size: '38 MB', pin: 1, col: 3, ts: now - 2),
      LibItem(id: 'l4', title: 'قوانين الكشافة', kind: 'pdf', url: Uri.base.resolve('test.pdf').toString(), size: '800 KB', pages: 6, ts: now - 3),
    ],
  );
}

class Gate extends StatefulWidget {
  const Gate({super.key});
  @override
  State<Gate> createState() => _GateState();
}

class _GateState extends State<Gate> {
  bool ready = false;
  bool demoMode = false;
  User? user;
  Map<String, dynamic>? me;
  String notice = '';
  StreamSubscription? sub;
  bool introDone = false;

  @override
  void initState() {
    super.initState();
    // harness: ?demo=<role> boots straight into the shell with preview data, no Firebase
    final dm = Uri.base.queryParameters['demo'];
    if (dm != null) introDone = true;
    if (dm == 'splash' || dm == 'login' || dm == 'qr' || dm == 'name') { // harness: logged-out screens
      if (Uri.base.queryParameters['theme'] == 'light') siteTheme.set(false);
      ready = dm != 'splash'; user = null;
      if (dm == 'qr' || dm == 'name') WidgetsBinding.instance.addPostFrameCallback((_) { if (mounted) Navigator.of(context).push(MaterialPageRoute(builder: (_) => dm == 'qr' ? const QrScanPage(fakeCamera: ColoredBox(color: Color(0xFF111111))) : const NameLogin())); });
      return;
    }
    if (dm != null) {
      demoMode = true;
      me = {'n': 'مارمينا صابر', 's': 'k', 'g': 'm', 'r': dm.isEmpty ? 'member' : dm, 'code': 'SC-1042'};
      ready = true;
      if (Uri.base.queryParameters['theme'] == 'light') siteTheme.set(false); // harness theme override
      return;
    }
    final t0 = DateTime.now();
    Future.delayed(const Duration(milliseconds: 9000), () { if (mounted && !introDone) setState(() => introDone = true); }); // safety only: the splash ends itself after its animation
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
      final wait = ready ? 0 : 2000 - DateTime.now().difference(t0).inMilliseconds;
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
    if (!ready || !introDone) child = AnnotatedRegion<SystemUiOverlayStyle>(key: const ValueKey('s'), value: overlayFor(true), child: Splash(onDone: () { if (mounted && !introDone) setState(() => introDone = true); }));
    else if (user == null && !demoMode) child = LoginHome(key: const ValueKey('l'), notice: notice);
    else child = Shell(key: const ValueKey('h'), me: me ?? {}, preset: demoMode ? demoShellData((me!['r'] ?? 'member') as String) : null);
    return AnimatedSwitcher(duration: const Duration(milliseconds: 300), child: child);
  }
}

/// Launch screen: solid dark, the emblem and a glass line traced around its silhouette (the site's
/// splash without the text), ~2 s in total.
class Splash extends StatefulWidget {
  final VoidCallback? onDone;
  const Splash({super.key, this.onDone});
  @override
  State<Splash> createState() => _SplashState();
}

class _SplashState extends State<Splash> with SingleTickerProviderStateMixin {
  late final AnimationController ac = AnimationController(vsync: this, duration: const Duration(milliseconds: 2000));
  @override
  void initState() {
    super.initState();
    // the clock starts when the logo is really on screen (not while the engine is still warming up),
    // so the whole outline drawing is seen from its first moment
    ac.addStatusListener((st) { if (st == AnimationStatus.completed) widget.onDone?.call(); });
    WidgetsBinding.instance.addPostFrameCallback((_) { WidgetsBinding.instance.addPostFrameCallback((_) { if (mounted) ac.forward(); }); });
  }
  @override
  void dispose() { ac.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext c) => Scaffold(
        backgroundColor: const Color(0xFF0A0818),
        body: Center(
          child: SizedBox(
            width: 250, height: 250,
            child: Stack(children: [
              const Positioned.fill(child: Emblem(250)),
              Positioned.fill(child: RepaintBoundary(child: AnimatedBuilder(animation: ac, builder: (_, __) => CustomPaint(painter: _TracePainter(Curves.easeOut.transform(Interval(.05, .65).transform(ac.value))))))),
            ]),
          ),
        ),
      );
}

class _TracePainter extends CustomPainter {
  final double t;
  _TracePainter(this.t);
  static Path? _full;
  static Path _path() {
    if (_full != null) return _full!;
    final n = kEmblemPath, p = Path()..moveTo(n[0], n[1]);
    for (var i = 2; i + 5 < n.length; i += 6) { p.cubicTo(n[i], n[i + 1], n[i + 2], n[i + 3], n[i + 4], n[i + 5]); }
    p.close();
    return _full = p;
  }
  @override
  void paint(Canvas canvas, Size size) {
    if (t <= 0) return;
    final k = size.width / 196 * (154 / 330);
    final full = _path();
    final part = Path();
    for (final m in full.computeMetrics()) { part.addPath(m.extractPath(0, m.length * t), Offset.zero); }
    canvas.save();
    canvas.translate(21 * size.width / 196 - 3.9 * size.width / 250, -1.5 * size.width / 250); // centred on the logo: path centre (124.8,122.6) vs logo centre (120.9,121.0) at 250
    canvas.scale(k, k);
    Paint st(Color col, double w) => Paint()..style = PaintingStyle.stroke..strokeJoin = StrokeJoin.round..strokeCap = StrokeCap.round..strokeWidth = w..color = col;
    canvas.save(); canvas.translate(0, 4); canvas.drawPath(part, st(const Color(0x61000000), 11)); canvas.restore();
    canvas.drawPath(part, st(const Color(0xF2FFFFFF), 10));
    canvas.drawPath(part, st(const Color(0xBFCFC6FF), 7.2));
    canvas.save(); canvas.translate(1.4, 1.6); canvas.drawPath(part, st(const Color(0xF2C9A24A), 1.3)); canvas.restore();
    canvas.save(); canvas.translate(-1.6, -1.8); canvas.drawPath(part, st(Colors.white, 1.9)); canvas.restore();
    canvas.restore();
  }
  @override
  bool shouldRepaint(_TracePainter o) => o.t != t;
}

/// The emblem, decoded at the size it is drawn (cheap on a 2GB phone) from the PNG so every
/// renderer shows it; the site ships the same mark as webp.
class Emblem extends StatelessWidget {
  final double size;
  const Emblem(this.size, {super.key});
  @override
  Widget build(BuildContext c) => DecoratedBox(
      // site: .logo{filter:drop-shadow(0 8px 14px rgba(45,37,99,.2))}
      decoration: const BoxDecoration(shape: BoxShape.circle, boxShadow: [BoxShadow(color: Color(0x332D2563), offset: Offset(0, 8), blurRadius: 14)]),
      child: Image.asset('assets/icons/logo-640.png',
      width: size, height: size, fit: BoxFit.contain,
      filterQuality: FilterQuality.medium,
      cacheWidth: (size * (MediaQuery.devicePixelRatioOf(c).clamp(1, 3))).round(),
      errorBuilder: (c, e, s) => Image.asset('assets/icons/logo-emblem-512.webp', width: size, height: size, fit: BoxFit.contain)));
}

class Brand extends StatelessWidget {
  const Brand({super.key});
  @override
  Widget build(BuildContext c) {
    final t = Site.of(c);
    final narrow = MediaQuery.of(c).size.width <= M.narrow;
    return Padding(
      // the site reserves this room at the brand's inline-end for the floating theme button
      padding: const EdgeInsetsDirectional.only(end: M.brandReserve),
      child: Row(children: [
        const Emblem(M.logo),
        const SizedBox(width: M.brandGap),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          Text('كشافة مارمينا وأبي سيفين', maxLines: 2, textAlign: TextAlign.start,
              style: TextStyle(fontSize: narrow ? M.brandTitleNarrow : M.brandTitle, fontWeight: FontWeight.w800, color: t.brandTitleColor, height: 1.55)),
          Text('شبرا الخيمة', style: TextStyle(fontSize: narrow ? M.brandSmallNarrow : M.brandSmall, color: t.muted)),
        ])),
      ]),
    );
  }
}

class PriBtn extends StatefulWidget {
  final String text; final VoidCallback? onTap; final bool sec; final bool busy; final Widget? glyph;
  const PriBtn(this.text, this.onTap, {super.key, this.sec = false, this.busy = false, this.glyph});
  @override
  State<PriBtn> createState() => _PriBtnState();
}

class _PriBtnState extends State<PriBtn> with SingleTickerProviderStateMixin {
  bool down = false;
  // site: .btn.pri:after sweeps a 45%-wide white sheen across on :active over .8s var(--e)
  // built here, not lazily: a controller first touched in dispose() crashes on a dead element
  late final AnimationController shine;
  @override
  void initState() {
    super.initState();
    shine = AnimationController(vsync: this, duration: const Duration(milliseconds: 800));
  }
  @override
  void dispose() { shine.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext c) {
    final t = Site.of(c);
    final sec = widget.sec;
    return GestureDetector(
      onTapDown: (_) { setState(() => down = true); if (!sec && !widget.busy) shine.forward(from: 0); },
      onTapUp: (_) { setState(() => down = false); if (!sec) shine.reverse(); },
      onTapCancel: () { setState(() => down = false); if (!sec) shine.reverse(); },
      onTap: widget.busy ? null : widget.onTap,
      child: AnimatedScale(
        scale: down ? M.pressScale : 1,
        duration: M.press,
        curve: M.ease,
        child: Container(
          height: M.btnH, width: double.infinity,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(M.btnR),
            gradient: sec ? null : t.priGrad,
            color: sec ? t.secBg : null,
            border: sec ? Border.all(color: t.secBorder, width: 1.7) : null,
            boxShadow: sec ? t.secShadow : t.priShadow,
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(M.btnR),
            child: Stack(children: [
              if (!sec) Positioned.fill(child: AnimatedBuilder(
                animation: shine,
                builder: (c, _) {
                  // CSS: .btn.pri:after is 45% wide and slides translateX(-260%) -> (260%) of its own
                  // width; as an Align alignment that is -5.25 -> 3.25 for a .45 widthFactor child
                  final v = M.ease.transform(shine.value);
                  return Align(
                    alignment: Alignment(-5.25 + 8.5 * v, 0),
                    child: FractionallySizedBox(
                      widthFactor: .45, heightFactor: 1,
                      child: const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(
                        begin: Alignment(-1, -0.17), end: Alignment(1, 0.17), // CSS 100deg
                        colors: [Colors.transparent, Color(0x52FFFFFF), Colors.transparent]))),
                    ),
                  );
                },
              )),
              Center(child: widget.busy
                  ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white))
                  : Row(mainAxisAlignment: MainAxisAlignment.center, mainAxisSize: MainAxisSize.min, children: [
                      if (widget.glyph != null) ...[widget.glyph!, const SizedBox(width: 8)],
                      Text(widget.text, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: sec ? t.secText : Colors.white)),
                    ])),
            ]),
          ),
        ),
      ),
    );
  }
}

/// site: .page.show .screen>*{animation:rise .5s var(--e) both} - each top-level block
/// fades in while rising 16px and scaling .99 -> 1
class Rise extends StatelessWidget {
  final Widget child;
  const Rise({super.key, required this.child});
  @override
  Widget build(BuildContext c) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: 1),
    duration: const Duration(milliseconds: 500),
    curve: M.ease,
    builder: (c, v, ch) => Opacity(
      opacity: v,
      child: Transform.translate(offset: Offset(0, 16 * (1 - v)), child: Transform.scale(scale: .99 + .01 * v, child: ch)),
    ),
    child: child,
  );
}

/// The site's QR mark on the primary button (same path, 20px, stroked).
class QrGlyph extends StatelessWidget {
  final Color color;
  const QrGlyph({super.key, required this.color});
  @override
  Widget build(BuildContext c) => CustomPaint(size: const Size(20, 20), painter: _QrPainter(color));
}

class _QrPainter extends CustomPainter {
  final Color color;
  _QrPainter(this.color);
  @override
  void paint(Canvas canvas, Size s) {
    final u = s.width / 24, p = Paint()
      ..color = color ..style = PaintingStyle.stroke ..strokeWidth = 2 * u
      ..strokeCap = StrokeCap.round ..strokeJoin = StrokeJoin.round;
    Path box(double x, double y, double w, double h) => Path()..addRect(Rect.fromLTWH(x * u, y * u, w * u, h * u));
    canvas.drawPath(box(3, 3, 7, 7), p);
    canvas.drawPath(box(14, 3, 7, 7), p);
    canvas.drawPath(box(3, 14, 7, 7), p);
    canvas.drawPath(box(14, 14, 3, 3), p);
    canvas.drawPath(box(19, 19, 2, 2), p);
  }
  @override
  bool shouldRepaint(_QrPainter old) => old.color != color;
}

/// Sun <-> moon theme button, same 44px circle and morph as the site.
class ThemeBtn extends StatefulWidget {
  const ThemeBtn({super.key});
  @override
  State<ThemeBtn> createState() => _ThemeBtnState();
}

class _ThemeBtnState extends State<ThemeBtn> with SingleTickerProviderStateMixin {
  late final AnimationController ctl = AnimationController(vsync: this, duration: const Duration(milliseconds: 700));
  bool? lastDark;
  @override
  void dispose() { ctl.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext c) {
    final dark = Site.of(c).dark;
    if (lastDark != dark) {
      lastDark = dark;
      if (dark) { ctl.forward(); } else { ctl.reverse(); }
    }
    final t = Site.of(c);
    return Semantics(
      button: true,
      label: dark ? 'تفعيل الوضع الفاتح' : 'تفعيل الوضع الداكن',
      child: GestureDetector(
        onTap: () => Site.ctlOf(c).toggle(),
        child: Container(
          width: M.themeBtn, height: M.themeBtn,
          decoration: BoxDecoration(shape: BoxShape.circle, color: dark ? null : t.themeBtnBg, gradient: dark ? const LinearGradient(begin: Alignment(-0.6, -1), end: Alignment(0.6, 1), colors: [Color(0x1FFFFFFF), Color(0x0AFFFFFF)]) : null, border: Border.all(color: t.themeBtnBorder), boxShadow: dark ? const [BoxShadow(color: Color(0x66000000), blurRadius: 16, offset: Offset(0, 6))] : null),
          child: AnimatedBuilder(
            animation: ctl,
            builder: (c, _) => CustomPaint(painter: _ThemePainter(ctl.value, t.sunColor, t.moonColor)),
          ),
        ),
      ),
    );
  }
}

class _ThemePainter extends CustomPainter {
  final double t; // 0 = sun, 1 = moon
  final Color sun, moon;
  _ThemePainter(this.t, this.sun, this.moon);
  @override
  void paint(Canvas canvas, Size s) {
    final u = s.width / 26, c = Offset(s.width / 2, s.height / 2);
    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.rotate(6.28318530718 * t); // the site turns the group a full circle
    canvas.translate(-c.dx, -c.dy);
    final sunP = Paint()..color = sun.withOpacity(1 - t)..style = PaintingStyle.stroke..strokeWidth = 1.8 * u..strokeCap = StrokeCap.round;
    if (t < 1) {
      canvas.drawCircle(c, 4.2 * u, sunP);
      for (var i = 0; i < 8; i++) {
        final a = 0.7853981634 * i;
        final o = Offset(0, 0);
        canvas.drawLine(c + Offset(o.dx + 7.8 * u * _cos(a), o.dy + 7.8 * u * _sin(a)), c + Offset(9.4 * u * _cos(a), 9.4 * u * _sin(a)), sunP);
      }
    }
    if (t > 0) {
      final moonP = Paint()..color = moon.withOpacity(t)..style = PaintingStyle.stroke..strokeWidth = 1.8 * u..strokeJoin = StrokeJoin.round;
      final outer = Path()..addOval(Rect.fromCircle(center: c.translate(-0.6 * u, 0), radius: 7.4 * u));
      final bite = Path()..addOval(Rect.fromCircle(center: c.translate(4.4 * u, -4.2 * u), radius: 7.2 * u));
      canvas.drawPath(Path.combine(PathOperation.difference, outer, bite), moonP);
    }
    canvas.restore();
  }
  double _cos(double a) => math.cos(a);
  double _sin(double a) => math.sin(a);
  @override
  bool shouldRepaint(_ThemePainter o) => o.t != t || o.sun != sun || o.moon != moon;
}

class LoginHome extends StatelessWidget {
  final String notice;
  const LoginHome({super.key, this.notice = ''});
  @override
  Widget build(BuildContext c) {
    final t = Site.of(c);
    final pad = MediaQuery.paddingOf(c);
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Stack(children: [
        Padding(
          // the site pads the screen box itself (24 top), then floats the button at 18 + safe area
          padding: EdgeInsetsDirectional.fromSTEB(M.padX, pad.top + M.padTop, M.padX, pad.bottom + M.padBottom),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const Rise(child: Brand()),
            const Spacer(),
            Rise(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
              if (notice.isNotEmpty) ...[
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  decoration: BoxDecoration(color: t.gold.withOpacity(.1), borderRadius: BorderRadius.circular(14), border: Border.all(color: t.gold.withOpacity(.2))),
                  child: Text(notice, textAlign: TextAlign.center, style: TextStyle(fontSize: 14, color: t.ink)),
                ),
                const SizedBox(height: 14),
              ],
              Text('تسجيل دخول', textAlign: TextAlign.center,
                  style: TextStyle(fontSize: M.loginH1, fontWeight: FontWeight.w900, color: t.heading, height: 1.25, letterSpacing: -0.2)),
              const SizedBox(height: 22),
              PriBtn('امسح الكارت', () => Navigator.of(c).push(MaterialPageRoute(builder: (_) => const QrScanPage())), glyph: QrGlyph(color: Colors.white)),
              const SizedBox(height: 12),
              PriBtn('دخول بالاسم', () => Navigator.of(c).push(MaterialPageRoute(builder: (_) => const NameLogin())), sec: true),
            ])),
            const Spacer(),
          ]),
        ),
        PositionedDirectional(top: pad.top + M.themeTop, end: M.themeInset, child: const ThemeBtn()),
      ]),
    );
  }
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

  Widget field(BuildContext c, String label, TextEditingController ctl, {bool pw = false}) { final t = Site.of(c); return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: t.navy)),
        const SizedBox(height: 6),
        Container(
          height: 54, padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(color: t.dark ? const Color(0x12FFFFFF) : const Color(0xEBFFFFFF), borderRadius: BorderRadius.circular(16), border: Border.all(color: t.line, width: 1.5)),
          child: Row(children: [
            Expanded(child: TextField(controller: ctl, obscureText: pw && !show, textAlign: TextAlign.right, textDirection: TextDirection.rtl, textAlignVertical: TextAlignVertical.center, cursorColor: t.navy2, decoration: InputDecoration(border: InputBorder.none, hintText: label, hintStyle: TextStyle(color: t.muted, fontSize: 14)), style: TextStyle(fontSize: 15, color: t.ink))),
            if (pw) GestureDetector(onTap: () => setState(() => show = !show), child: Icon(show ? Icons.visibility_off_outlined : Icons.visibility_outlined, color: t.muted, size: 20)),
          ]),
        ),
      ]); }

  @override
  Widget build(BuildContext c) { final t = Site.of(c); return Scaffold(
        backgroundColor: Colors.transparent,
        body: Container(
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
              child: Column(children: [
                Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                  GestureDetector(onTap: () => Navigator.pop(c), child: Container(width: 40, height: 40, decoration: BoxDecoration(color: t.dark ? const Color(0x12FFFFFF) : const Color(0xBFFFFFFF), border: Border.all(color: t.line), borderRadius: BorderRadius.circular(14)), child: Icon(Icons.arrow_back, color: t.navy, size: 20))),
                  Text('دخول', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: t.heading)),
                  const SizedBox(width: 40),
                ]),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(color: t.dark ? const Color(0x0FFFFFFF) : const Color(0xC7FFFFFF), borderRadius: BorderRadius.circular(22), border: Border.all(color: t.line)),
                  child: Column(children: [
                    field(c, 'الاسم', name), const SizedBox(height: 12),
                    field(c, 'كلمة السر', pass, pw: true), const SizedBox(height: 12),
                    PriBtn('دخول', go, busy: busy),
                  ]),
                ),
                const Spacer(),
              ]),
            ),
          ),
        ),
      ); }
}

class Shell extends StatefulWidget {
  final Map<String, dynamic> me;
  final AppData? preset;
  const Shell({super.key, required this.me, this.preset});
  @override
  State<Shell> createState() => _ShellState();
}

class _KeepAlive extends StatefulWidget {
  final Widget child;
  const _KeepAlive(this.child);
  @override
  State<_KeepAlive> createState() => _KeepAliveState();
}

class _KeepAliveState extends State<_KeepAlive> with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;
  @override
  Widget build(BuildContext c) { super.build(c); return widget.child; }
}

class _ShellState extends State<Shell> {
  int i = 0;
  final PageController pc = PageController();
  bool _go = false;
  void _goTo(int k) {
    if (k == i && !_go) return;
    setState(() => i = k);
    _go = true;
    pc.animateToPage(k, duration: const Duration(milliseconds: 300), curve: Curves.easeOutCubic).whenComplete(() => _go = false);
  }
  late final AppData data = widget.preset ?? AppData();
  @override
  void initState() {
    super.initState();
    data.addListener(_tick);
    if (widget.preset == null) data.load(widget.me);
  }

  void _tick() { if (mounted) setState(() {}); }

  @override
  void dispose() { pc.dispose(); data.removeListener(_tick); data.dispose(); super.dispose(); }

  void logout() {
    data.stop();
    FirebaseAuth.instance.signOut().then((_) => wipeSess());
  }

  @override
  Widget build(BuildContext c) {
    final n = (data.me['n'] ?? '') as String;
    final photo = (data.me['photo'] ?? '') as String;
    const titles = ['', 'الأخبار', 'المكتبة', 'حسابي'];
    return Scaffold(
      backgroundColor: Colors.transparent, // the app-level SiteBackground shows through
      body: Stack(children: [
        Column(children: [
          TopBar(title: i == 0 ? null : titles[i], name: n, photo: photo, onAvatar: () => _goTo(3)),
          Expanded(child: Padding(
            padding: EdgeInsets.zero, // content scrolls under the floating tabbar, like the site; PageScroll pads inside the scroller so card shadows are not clipped
            child: PageView(
              controller: pc,
              physics: const PageScrollPhysics(parent: ClampingScrollPhysics()),
              onPageChanged: (k) { if (!_go && k != i) setState(() => i = k); },
              children: [
                _KeepAlive(HomeTab(data, _goTo)),
                _KeepAlive(NewsTab(data)),
                _KeepAlive(LibraryTab(data)),
                _KeepAlive(ProfileTab(data, logout)),
              ],
            ),
          )),
        ]),
        Positioned(left: 0, right: 0, bottom: 0, child: NavBar(index: i, onTap: _goTo)),
      ]),
    );
  }
}

/// The site's .top sticky bar: translucent blurred header, greeting + name on home, page title on the other tabs, avatar at the end.
class TopBar extends StatelessWidget {
  final String? title;
  final String name, photo;
  final VoidCallback onAvatar;
  const TopBar({super.key, this.title, required this.name, required this.photo, required this.onAvatar});
  @override
  Widget build(BuildContext c) {
    final t = Site.of(c);
    return ClipRRect(
      borderRadius: const BorderRadius.vertical(bottom: Radius.circular(20)),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: Container(
          decoration: BoxDecoration(
            gradient: t.dark ? const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xCC080712), Color(0x80080712)]) : null,
            color: t.dark ? null : const Color(0xE0FFFAF0), // rgba(255,250,240,.88)
            border: t.dark ? const Border(bottom: BorderSide(color: Color(0x0FFFFFFF))) : null,
          ),
          padding: const EdgeInsets.fromLTRB(M.padX, 12, M.padX, 10),
          child: SafeArea(
            bottom: false,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 44),
              child: Row(children: [
                Expanded(
                  child: title != null
                      ? Align(alignment: AlignmentDirectional.centerStart, child: Text(title!, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 21, fontWeight: FontWeight.w800, color: t.heading)))
                      : Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                          Text('أهلاً', style: TextStyle(fontSize: M.meta, color: t.muted, height: 1.6)),
                          Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: t.heading, height: 1.5)),
                        ]),
                ),
                const SizedBox(width: 10),
                const ThemeBtn(),
                const SizedBox(width: 10),
                TopAvatar(name: name, photo: photo, onTap: onAvatar),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// The site's .avatar: 44px circle, navy gradient (purple glow in dark), photo or first letter, :active scale .9.
class TopAvatar extends StatelessWidget {
  final String name, photo;
  final VoidCallback onTap;
  const TopAvatar({super.key, required this.name, required this.photo, required this.onTap});
  @override
  Widget build(BuildContext c) {
    final t = Site.of(c);
    return TapScale(
      onTap: onTap,
      child: Container(
        width: M.avatar, height: M.avatar,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: t.priGrad, // 140deg navy2->navy in light, the purple --gl in dark
          boxShadow: t.dark ? const [BoxShadow(color: Color(0x1FFFFFFF), blurRadius: 0, spreadRadius: .5)] : null,
          image: photo.isNotEmpty ? DecorationImage(image: CachedNetworkImageProvider(photo), fit: BoxFit.cover) : null,
        ),
        child: photo.isEmpty
            ? Center(child: Text(name.isEmpty ? '' : name.characters.first, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 17)))
            : null,
      ),
    );
  }
}

/// The site's :active scale press feedback (.2s var(--e)).
class TapScale extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final double scale;
  const TapScale({super.key, required this.child, this.onTap, this.scale = .9});
  @override
  State<TapScale> createState() => _TapScaleState();
}

class _TapScaleState extends State<TapScale> {
  bool down = false;
  @override
  Widget build(BuildContext c) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        onTapDown: (_) => setState(() => down = true),
        onTapUp: (_) => setState(() => down = false),
        onTapCancel: () => setState(() => down = false),
        child: AnimatedScale(scale: down ? widget.scale : 1, duration: M.press, curve: M.ease, child: widget.child),
      );
}

/// The site's @keyframes pop on the active tab icon (.45s var(--e)): y+4/s.85 -> y-3/s1.08 at 60% -> rest.
class TabPop extends StatelessWidget {
  final bool active;
  final Widget child;
  const TabPop({super.key, required this.active, required this.child});
  @override
  Widget build(BuildContext c) => TweenAnimationBuilder<double>(
        key: ValueKey(active),
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 300),
        curve: M.ease,
        builder: (c, v, ch) {
          if (!active) return ch!;
          final double y, s;
          if (v < .6) {
            final u = v / .6;
            y = 4 - 7 * u;
            s = .85 + .23 * u;
          } else {
            final u = (v - .6) / .4;
            y = -3 + 3 * u;
            s = 1.08 - .08 * u;
          }
          return Transform.translate(offset: Offset(0, y), child: Transform.scale(scale: s, child: ch));
        },
        child: child,
      );
}


/// Bottom navigation, exact site .tabbar spec: floating glass bar 66px, sliding .tab-ind pill, pop on the active icon.
class NavBar extends StatelessWidget {
  final int index;
  final void Function(int) onTap;
  const NavBar({super.key, required this.index, required this.onTap});
  static const labels = ['الرئيسية', 'الأخبار', 'المكتبة', 'حسابي'];
  @override
  Widget build(BuildContext c) {
    final t = Site.of(c);
    final ts = MediaQuery.textScalerOf(c).clamp(maxScaleFactor: 1.15);
    final off = t.dark ? const Color(0xFF8E8CAB) : const Color(0xFF3A3566); // site: .tabbar div colour in light
    final on = t.dark ? const Color(0xFFD4CFFF) : t.navy2;
    return Padding(
      padding: EdgeInsets.fromLTRB(14, 0, 14, M.tabBottom + MediaQuery.paddingOf(c).bottom),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: M.tabMax),
          child: Container(
            height: M.tabH,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(M.tabR),
              boxShadow: t.dark
                  ? const [BoxShadow(color: Color(0x99000000), blurRadius: 38, offset: Offset(0, 16))]
                  : const [BoxShadow(color: Color(0x2E2D2563), blurRadius: 34, offset: Offset(0, 14)), BoxShadow(color: Color(0x142D2563), blurRadius: 8, offset: Offset(0, 2))],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(M.tabR),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: t.dark ? 12 : 16, sigmaY: t.dark ? 12 : 16),
                child: Container(
                  decoration: BoxDecoration(
                    color: t.dark ? null : const Color(0x9EFFFFFF), // light: .62 glass (site .9 read as solid white)
                    gradient: t.dark ? const LinearGradient(begin: Alignment(-0.36, -1), end: Alignment(0.36, 1), colors: [Color(0x1AFFFFFF), Color(0x08FFFFFF)]) : null, // 160deg
                    border: t.dark ? Border.all(color: const Color(0x17FFFFFF)) : null,
                    borderRadius: BorderRadius.circular(M.tabR),
                  ),
                  padding: const EdgeInsets.all(6),
                  child: LayoutBuilder(builder: (c, bc) {
                    final tw = bc.maxWidth / 4;
                    return Stack(children: [
                      // .tab-ind: the sliding pill, 150deg tint + inset hairline, .34s var(--e)
                      AnimatedPositionedDirectional(
                        duration: M.tabSlide,
                        curve: M.ease,
                        start: index * tw,
                        top: 0, bottom: 0, width: tw,
                        child: Container(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(18),
                            gradient: LinearGradient(
                              begin: const Alignment(-0.58, -1), end: const Alignment(0.58, 1),
                              colors: t.dark ? const [Color(0x4D8B7DFF), Color(0x1A8B7DFF)] : const [Color(0x2E4A3D99), Color(0x174A3D99)],
                            ),
                            border: Border.all(color: t.dark ? const Color(0x47AA9EFF) : const Color(0x1A4A3D99)),
                            boxShadow: t.dark
                                ? null
                                : const [BoxShadow(color: Color(0x334A3D99), blurRadius: 16, offset: Offset(0, 5))],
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
                              child: TapScale(
                                onTap: () => onTap(k),
                                child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                                  TabPop(active: k == index, child: SizedBox(width: 22, height: 22, child: CustomPaint(painter: NavIcon(k, k == index ? on : off)))),
                                  const SizedBox(height: 3),
                                  Text(labels[k], maxLines: 1, textScaler: ts, style: TextStyle(fontSize: M.tab, fontWeight: k == index ? FontWeight.w800 : FontWeight.w500, color: k == index ? on : off)),
                                ]),
                              ),
                            ),
                          ),
                      ]),
                    ]);
                  }),
                ),
              ),
            ),
          ),
        ),
      ),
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
