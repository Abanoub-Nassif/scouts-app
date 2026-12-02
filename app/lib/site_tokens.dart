// Design tokens copied from the live site (assets/app.css, assets/dark.css, dash.css).
// One place for every colour, size, radius, shadow and timing so the app matches the site
// pixel for pixel instead of each screen picking its own numbers.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show SystemUiOverlayStyle;
import 'package:shared_preferences/shared_preferences.dart';

/// Fixed measurements taken from the site's CSS. Values are CSS px == logical px.
class M {
  // layout
  static const screenMax = 460.0;
  static const padX = 20.0, padTop = 24.0, padBottom = 140.0; // site: .screen{padding:24px 20px 140px}
  static const padXWide = 26.0, padTopWide = 34.0;
  static const gap = 16.0;
  // controls
  static const btnH = 56.0, btnR = 18.0;
  static const inputH = 54.0, inputR = 16.0;
  static const cardR = 22.0;
  static const avatar = 44.0;
  static const logo = 58.0;
  static const brandGap = 12.0;
  static const themeBtn = 44.0;
  static const themeTop = 18.0, themeInset = 20.0;
  /// the site reserves this much room at the brand's inline-end so the floating theme
  /// button can never sit on the title (dark.css: #pg-login .brand{padding-inline-end:50px})
  static const brandReserve = 50.0;
  // tab bar
  static const tabH = 66.0, tabR = 24.0, tabBottom = 14.0, tabMax = 430.0, tabInset = 28.0;
  // radii
  static const r999 = 999.0;
  // type
  static const h1 = 27.0;
  static const loginH1 = 36.0;
  static const brandTitle = 16.0, brandTitleNarrow = 14.0;
  static const brandSmall = 13.0, brandSmallNarrow = 12.0;
  static const body = 15.0;
  static const meta = 13.5;
  static const chip = 13.0;
  static const tab = 12.0;
  static const sub = 14.5;
  static const narrow = 430.0; // site: @media(max-width:430px)
  // motion (site timings)
  static const rise = Duration(milliseconds: 500);
  static const riseStep = Duration(milliseconds: 50);
  static const press = Duration(milliseconds: 200);
  static const tabSlide = Duration(milliseconds: 340);
  static const sheet = Duration(milliseconds: 280);
  static const themeSwitch = Duration(milliseconds: 520);
  static const ease = Cubic(0.22, 1, 0.36, 1); // --e
  static const easeInOut = Cubic(0.65, 0, 0.35, 1);
  static const pressScale = 0.965;
}

/// Everything the site swaps between its two themes.
class SiteTheme {
  final bool dark;
  const SiteTheme(this.dark);

  // palette (dark values are the site's --navy/--navy2/--ink/--muted overrides)
  Color get navy => dark ? const Color(0xFFCFC9FF) : const Color(0xFF2D2563);
  Color get navy2 => dark ? const Color(0xFF9A8CFF) : const Color(0xFF4A3D99);
  Color get ink => dark ? const Color(0xFFE9E7F5) : const Color(0xFF1C2A44);
  Color get muted => dark ? const Color(0xFF9A98B5) : const Color(0xFF5B6274);
  Color get gold => dark ? const Color(0xFFD8B45C) : const Color(0xFFC9A24A);
  Color get line => dark ? const Color(0x17FFFFFF) : const Color(0x1A2D2563);
  Color get heading => dark ? const Color(0xFFD9D4FF) : const Color(0xFF2D2563);
  Color get brandTitleColor => dark ? const Color(0xFFECE9FB) : const Color(0xFF2D2563);
  Color get bodyText => dark ? const Color(0xFFB4B2CC) : const Color(0xFF5B6274);

  // page background: the site's body gradient, painted once behind everything
  List<Color> get pageStops => dark
      ? const [Color(0xFF05050A), Color(0xFF0A0818), Color(0xFF0D0B22)]
      : const [Color(0xFFFFFAF0), Color(0xFFF7EAD0), Color(0xFFEFD9AB)];
  List<double> get pagePositions => dark ? const [0, .5, 1] : const [0, .45, 1];

  // the three fixed radial glows the site paints over the dark background
  // glows removed (1.0.6): calmer background, blur only
  List<SiteGlow> get glows => const [];

  // buttons
  LinearGradient get priGrad => dark
      ? const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF8B7DFF), Color(0xFF5A49C9)]) // 140deg
      : const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF4A3D99), Color(0xFF2D2563)]);
  List<BoxShadow> get priShadow => dark
      ? const [BoxShadow(color: Color(0x40000000), blurRadius: 14, offset: Offset(0, 6))]
      : const [BoxShadow(color: Color(0x3D2D2563), blurRadius: 24, offset: Offset(0, 12))];
  Color get secBg => dark ? const Color(0x0FFFFFFF) : const Color(0x0F2D2563);
  Color get secText => dark ? const Color(0xFFD4CFFF) : const Color(0xFF2D2563);
  Color get secBorder => dark ? const Color(0x57AA9EFF) : const Color(0x522D2563);
  List<BoxShadow> get secShadow => dark
      ? const [BoxShadow(color: Color(0x14FFFFFF), blurRadius: 1, offset: Offset(0, 1))]
      : const [BoxShadow(color: Color(0x142D2563), blurRadius: 16, offset: Offset(0, 6))];

  // glass surfaces (cards, bars)
  List<Color> get glass => dark ? const [Color(0x13FFFFFF), Color(0x06FFFFFF)] : const [Color(0xC7FFFFFF), Color(0xC7FFFFFF)];
  Color get glassBorder => dark ? const Color(0x17FFFFFF) : const Color(0xE6FFFFFF);
  Color get glassTop => dark ? const Color(0x1FFFFFFF) : const Color(0x00FFFFFF);
  List<BoxShadow> get cardShadow => dark
      ? const [BoxShadow(color: Color(0x8C000000), blurRadius: 26, offset: Offset(0, 10))]
      : const [BoxShadow(color: Color(0x1A785A1E), blurRadius: 26, offset: Offset(0, 10))];

  // theme button
  Color get themeBtnBg => dark ? const Color(0x1FFFFFFF) : const Color(0xB3FFFFFF);
  Color get themeBtnBorder => dark ? const Color(0x1AFFFFFF) : const Color(0x1A2D2563);
  Color get themeIcon => dark ? const Color(0xFFCFC9FF) : const Color(0xFF2D2563);
  Color get sunColor => dark ? const Color(0xFFCFC9FF) : const Color(0xFFC9A24A);
  Color get moonColor => dark ? const Color(0xFFCFC9FF) : const Color(0xFF2D2563);

  BoxDecoration get pageDeco => BoxDecoration(
        gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: pageStops, stops: pagePositions),
      );
}

class SiteGlow {
  final Alignment at;
  final Size radius; // fraction of the box
  final Color color;
  const SiteGlow(this.at, this.radius, this.color);
}

/// Holds the chosen theme: dark by default, persisted under the site's own key.
class SiteThemeCtl extends ChangeNotifier {
  static const key = 'scouts-theme';
  bool dark = true;
  SiteTheme get t => SiteTheme(dark);

  Future<void> load() async {
    try {
      final p = await SharedPreferences.getInstance();
      dark = p.getString(key) != 'light';
    } catch (_) {}
    notifyListeners();
  }

  Future<void> set(bool d) async {
    if (dark == d) return;
    dark = d;
    notifyListeners();
    try { (await SharedPreferences.getInstance()).setString(key, d ? 'dark' : 'light'); } catch (_) {}
  }

  Future<void> toggle() => set(!dark);
}

/// Paints the page gradient (and the dark glows) behind a whole screen, so no scroll
/// position or section can ever show a flat band.
/// status/nav bar icons: light on dark surfaces, dark on light ones
SystemUiOverlayStyle overlayFor(bool dark) => SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: dark ? Brightness.light : Brightness.dark,
      statusBarBrightness: dark ? Brightness.dark : Brightness.light,
      systemNavigationBarColor: Colors.transparent,
      systemNavigationBarIconBrightness: dark ? Brightness.light : Brightness.dark,
      systemNavigationBarDividerColor: Colors.transparent,
      systemNavigationBarContrastEnforced: false,
    );

class SiteBackground extends StatelessWidget {
  final Widget child;
  const SiteBackground({super.key, required this.child});

  @override
  Widget build(BuildContext c) {
    final t = Site.of(c);
    return AnnotatedRegion<SystemUiOverlayStyle>(value: overlayFor(t.dark), child: DecoratedBox(
      decoration: t.pageDeco,
      child: t.glows.isEmpty
          ? child
          : Stack(fit: StackFit.expand, children: [
              CustomPaint(painter: _GlowPainter(t.glows), size: Size.infinite),
              child,
            ]),
    ));
  }
}

class _GlowPainter extends CustomPainter {
  final List<SiteGlow> glows;
  _GlowPainter(this.glows);
  @override
  void paint(Canvas canvas, Size size) {
    for (final g in glows) {
      final r = Size(size.width * g.radius.width, size.height * g.radius.height);
      final center = Offset(
        (g.at.x + 1) / 2 * size.width,
        (g.at.y + 1) / 2 * size.height,
      );
      final rect = Rect.fromCenter(center: center, width: r.width * 2, height: r.height * 2);
      // site: radial-gradient(W H at X Y, color, transparent 70%) - the fade completes at 70% of the radius
      final shader = RadialGradient(colors: [g.color, g.color.withAlpha(0)], stops: const [0.0, 0.7]).createShader(rect);
      canvas.drawRect(rect, Paint()..shader = shader);
    }
  }

  @override
  bool shouldRepaint(_GlowPainter old) => old.glows != glows;
}

/// Inherited access to the current theme.
class Site extends InheritedNotifier<SiteThemeCtl> {
  const Site({super.key, required SiteThemeCtl ctl, required super.child}) : super(notifier: ctl);
  static SiteTheme of(BuildContext c) => SiteTheme(c.dependOnInheritedWidgetOfExactType<Site>()?.notifier?.dark ?? true);
  static SiteThemeCtl ctlOf(BuildContext c) => c.dependOnInheritedWidgetOfExactType<Site>()!.notifier!;
}
