import 'dart:ui' show ImageFilter;
import 'package:flutter/material.dart';
import 'site_tokens.dart';

/// site .modal: dim backdrop (light: rgba(22,16,48,.52) + blur 7; dark: rgba(3,2,10,.72), no blur),
/// fades in .25s, the sheet rises 22px and scales .97 to 1 over .34s var(--e)
Future<T?> showSiteDialog<T>({required BuildContext context, required WidgetBuilder builder, bool dismissible = true}) {
  return showGeneralDialog<T>(
    context: context,
    barrierDismissible: dismissible,
    barrierLabel: 'close',
    barrierColor: Colors.transparent,
    transitionDuration: const Duration(milliseconds: 340),
    pageBuilder: (c, a, b) => builder(c),
    transitionBuilder: (c, a, b, child) {
      final t = Site.of(c);
      final fade = CurvedAnimation(parent: a, curve: const Interval(0, .75, curve: Curves.easeOut));
      final rise = CurvedAnimation(parent: a, curve: M.ease);
      final tint = Container(color: t.dark ? const Color(0xB803020A) : const Color(0x85161030));
      return Stack(children: [
        Positioned.fill(
          child: GestureDetector(
            onTap: dismissible ? () => Navigator.of(c).maybePop() : null,
            child: FadeTransition(
              opacity: fade,
              child: t.dark ? tint : BackdropFilter(filter: ImageFilter.blur(sigmaX: 7, sigmaY: 7), child: tint),
            ),
          ),
        ),
        FadeTransition(
          opacity: fade,
          child: AnimatedBuilder(
            animation: rise,
            builder: (_, ch) => Transform.translate(
              offset: Offset(0, 22 * (1 - rise.value)),
              child: Transform.scale(scale: .97 + .03 * rise.value, child: ch),
            ),
            child: child,
          ),
        ),
      ]);
    },
  );
}

/// site .msheet: 26px radius, 20px padding, max 520 wide, 18px outside gap
class SiteSheet extends StatelessWidget {
  final String title; final String? sub; final Widget child; final List<Widget> foot; final VoidCallback? onClose;
  const SiteSheet({super.key, required this.title, this.sub, required this.child, this.foot = const [], this.onClose});
  @override
  Widget build(BuildContext c) {
    final t = Site.of(c);
    final h = MediaQuery.sizeOf(c).height;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: 520, maxHeight: h * .9),
          child: Material(
            color: Colors.transparent,
            child: Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: t.dark ? null : const Color(0xFFFFFDF8),
                gradient: t.dark ? const LinearGradient(begin: Alignment(-.36, -1), end: Alignment(.36, 1), colors: [Color(0xFF17142F), Color(0xFF0D0B20)]) : null,
                borderRadius: BorderRadius.circular(26),
                border: t.dark ? Border.all(color: const Color(0x17FFFFFF)) : null,
                boxShadow: [BoxShadow(color: t.dark ? const Color(0xA6000000) : const Color(0x61120C28), blurRadius: 60, offset: const Offset(0, 30))],
              ),
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(title, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: t.heading, height: 1.5)),
                    if (sub != null) Padding(padding: const EdgeInsets.only(top: 3), child: Text(sub!, style: TextStyle(fontSize: 11.5, color: t.muted, height: 1.5))),
                  ])),
                  const SizedBox(width: 10),
                  CloseDot(onClose ?? () => Navigator.of(c).maybePop()),
                ]),
                const SizedBox(height: 14),
                Flexible(child: SingleChildScrollView(child: child)),
                if (foot.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 14), child: Row(children: foot)),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// site .mx: 36px round close button
class CloseDot extends StatelessWidget {
  final VoidCallback onTap;
  const CloseDot(this.onTap, {super.key});
  @override
  Widget build(BuildContext c) {
    final t = Site.of(c);
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 36, height: 36,
        decoration: BoxDecoration(shape: BoxShape.circle, color: t.dark ? const Color(0x0FFFFFFF) : Colors.white, border: Border.all(color: t.line)),
        child: Icon(Icons.close_rounded, size: 16, color: t.navy),
      ),
    );
  }
}

/// site .mfoot .dbtn: 48px, radius 14, 14px w700; ghost = outlined
class DBtn extends StatelessWidget {
  final String text; final VoidCallback? onTap; final bool ghost; final bool danger; final IconData? icon;
  const DBtn(this.text, this.onTap, {super.key, this.ghost = false, this.danger = false, this.icon});
  @override
  Widget build(BuildContext c) {
    final t = Site.of(c);
    final fg = ghost ? t.navy : Colors.white;
    final deco = ghost
        ? BoxDecoration(color: t.dark ? const Color(0x0FFFFFFF) : const Color(0xD9FFFFFF), borderRadius: BorderRadius.circular(14), border: Border.all(color: t.line, width: 1.5))
        : BoxDecoration(
            gradient: danger
                ? const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFFD4503F), Color(0xFFB13323)])
                : t.priGrad,
            borderRadius: BorderRadius.circular(14),
            boxShadow: t.priShadow,
          );
    return GestureDetector(
      onTap: onTap,
      child: Opacity(
        opacity: onTap == null ? .5 : 1,
        child: Container(
          height: 48,
          padding: const EdgeInsets.symmetric(horizontal: 18),
          alignment: Alignment.center,
          decoration: deco,
          child: Row(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
            if (icon != null) ...[Icon(icon, size: 17, color: fg), const SizedBox(width: 8)],
            Text(text, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: fg, height: 1.2)),
          ]),
        ),
      ),
    );
  }
}

/// Drop-in for AlertDialog: renders the site .msheet look (dark aware).
/// TextButton actions become site buttons: first = ghost, last = primary (red when its text is red).
class SiteAlert extends StatelessWidget {
  final Color? backgroundColor; final Widget? title; final Widget? content; final List<Widget> actions;
  const SiteAlert({super.key, this.backgroundColor, this.title, this.content, this.actions = const []});
  @override
  Widget build(BuildContext c) {
    final t = Site.of(c);
    final ttl = title is Text ? ((title as Text).data ?? '') : '';
    final base = Theme.of(c);
    final themed = base.copyWith(
      textTheme: base.textTheme.apply(bodyColor: t.ink, displayColor: t.heading),
      listTileTheme: ListTileThemeData(textColor: t.ink, iconColor: t.navy),
      dropdownMenuTheme: DropdownMenuThemeData(textStyle: TextStyle(color: t.ink)),
      canvasColor: t.dark ? const Color(0xFF17142F) : const Color(0xFFFFFDF8),
      inputDecorationTheme: InputDecorationTheme(
        labelStyle: TextStyle(color: t.muted, fontSize: 13),
        hintStyle: TextStyle(color: t.muted),
        enabledBorder: UnderlineInputBorder(borderSide: BorderSide(color: t.line)),
        focusedBorder: UnderlineInputBorder(borderSide: BorderSide(color: t.navy, width: 1.5)),
      ),
    );
    final btns = <Widget>[];
    for (var i = 0; i < actions.length; i++) {
      final a = actions[i];
      if (a is TextButton) {
        final ch = a.child;
        final txt = ch is Text ? (ch.data ?? '') : '';
        final red = ch is Text && ch.style?.color != null && ch.style!.color!.red > 150 && ch.style!.color!.green < 90;
        final last = i == actions.length - 1;
        if (btns.isNotEmpty) btns.add(const SizedBox(width: 10));
        btns.add(Expanded(child: DBtn(txt, a.onPressed, ghost: !last, danger: red)));
      } else {
        btns.add(a);
      }
    }
    return Theme(
      data: themed,
      child: SiteSheet(
        title: ttl,
        child: content ?? const SizedBox.shrink(),
        foot: btns,
      ),
    );
  }
}
