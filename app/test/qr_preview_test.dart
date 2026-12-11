/* Screenshots for the QR scanner preview change.
 *
 * The scanner's own preview only exists on a device: the widget we test with stands in for the
 * camera, so these shots cannot show the real stream. What they DO show, and what they are for:
 *   - the page at a phone and at a tablet size, with a picture in the camera box, so the corner
 *     marks and the scan line can be checked against what the picture actually occupies;
 *   - side by side, the two ways a 16:9 camera picture can be put in the box: stretched
 *     (BoxFit.fill, the old behaviour) and cropped (BoxFit.cover, the scanner's behaviour now).
 * The box is square, like the QR code he scans. The picture inside it is covered, not fitted: the
 * 16:9 test picture loses its long sides and keeps its circles round, which is what the real 4:3
 * camera stream does inside the same square. The picture is a grid with circles so a stretch is
 * visible to the eye.
 */
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:scouts_app/main.dart';
import 'package:scouts_app/qr.dart';
import 'package:scouts_app/site_tokens.dart';

Future<void> loadFonts() async {
  final l = FontLoader('Kufi');
  for (final f in ['400', '600', '700']) {
    l.addFont(Future.value(ByteData.sublistView(File('assets/fonts/Kufi-$f.ttf').readAsBytesSync())));
  }
  await l.load();
  final icons = File('${Platform.environment['HOME']}/w/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
  if (!icons.existsSync()) return; // no MaterialIcons here: the shots below are skipped
  final i = FontLoader('MaterialIcons');
  i.addFont(Future.value(ByteData.sublistView(icons.readAsBytesSync())));
  await i.load();
}

final themeCtl = SiteThemeCtl();

Widget app(Widget home) => MaterialApp(
      debugShowCheckedModeBanner: false,
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar')],
      localizationsDelegates: const [GlobalMaterialLocalizations.delegate, GlobalWidgetsLocalizations.delegate, GlobalCupertinoLocalizations.delegate],
      theme: ThemeData(fontFamily: 'Kufi', colorScheme: ColorScheme.fromSeed(seedColor: navy), useMaterial3: true),
      home: home,
      builder: (c, w) => Site(ctl: themeCtl, child: SiteBackground(child: w!)),
    );

/// what a camera picture looks like: a grid of squares with circles in them
class Picture extends StatelessWidget {
  final BoxFit fit;
  const Picture({super.key, this.fit = BoxFit.cover});
  @override
  Widget build(BuildContext c) => SizedBox.expand(child: FittedBox(fit: fit, child: CustomPaint(size: const Size(1280, 720), painter: _Grid())));
}

class _Grid extends CustomPainter {
  @override
  void paint(Canvas canvas, Size s) {
    canvas.drawRect(Offset.zero & s, Paint()..color = const Color(0xFF2E3440));
    final p = Paint()..color = const Color(0xFF6E7A8F)..strokeWidth = 2;
    for (var x = 0.0; x <= s.width; x += s.width / 8) {
      canvas.drawLine(Offset(x, 0), Offset(x, s.height), p);
    }
    for (var y = 0.0; y <= s.height; y += s.height / 5) {
      canvas.drawLine(Offset(0, y), Offset(s.width, y), p);
    }
    final c1 = Paint()..color = const Color(0xFFE5C07B);
    canvas.drawCircle(Offset(s.width * .25, s.height * .5), s.height * .22, c1);
    final c2 = Paint()..color = const Color(0xFF98C379);
    canvas.drawCircle(Offset(s.width * .75, s.height * .5), s.height * .22, c2);
    // a face-like shape in the middle: a stretch is obvious on a circle, a crop is not
    final w = Paint()..color = const Color(0xFFDCDFE4)..strokeWidth = s.height * .04..style = PaintingStyle.stroke;
    canvas.drawRect(Rect.fromCenter(center: Offset(s.width * .5, s.height * .5), width: s.width * .18, height: s.height * .5), w);
  }

  @override
  bool shouldRepaint(_Grid o) => false;
}

void main() {
  setUpAll(loadFonts);

  /* this harness needs the MaterialIcons font, which lives in the flutter SDK cache: on a machine
     without it the shots cannot be compared, so the tests skip instead of failing */
  final iconsThere = File('${Platform.environment['HOME']}/w/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf').existsSync();

  /* the sizes the frame's arithmetic has to survive. 'short' is the ordinary short phone with real
     safe-area insets, where the square still fits whole. 'shrink' leaves about 171 of free space,
     between the 120 floor and the full side, so the square shrinks to fit instead of clipping the
     name link. 'tight' leaves about 71, under the floor. 'tiny' leaves a negative number, the case
     that used to collapse the frame, and has to land on the floor without throwing.
     'tablet' is the other end: the width cap decides there, not the height. */
  for (final c in [
    (const Size(360, 740), 'phone', 0.0),
    (const Size(360, 640), 'short', 24.0),
    (const Size(360, 520), 'shrink', 24.0),
    (const Size(360, 420), 'tight', 24.0),
    (const Size(360, 330), 'tiny', 24.0),
    (const Size(800, 1200), 'tablet', 0.0),
  ]) {
    final (size, tag, inset) = c;
    testWidgets('scanner $tag', (t) async {
      if (!iconsThere) return;
      t.view.physicalSize = size * 2;
      t.view.devicePixelRatio = 2;
      t.view.padding = FakeViewPadding(top: inset * 2, bottom: inset * 2);
      addTearDown(t.view.reset);
      await t.pumpWidget(app(QrScanPage(fakeCamera: const Picture(fit: BoxFit.cover))));
      await t.pump(const Duration(milliseconds: 900));
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('shots/qr-$tag-after.png'));
    });

    testWidgets('scanner $tag old stretch', (t) async {
      if (!iconsThere) return;
      t.view.physicalSize = size * 2;
      t.view.devicePixelRatio = 2;
      t.view.padding = FakeViewPadding(top: inset * 2, bottom: inset * 2);
      addTearDown(t.view.reset);
      await t.pumpWidget(app(QrScanPage(fakeCamera: const Picture(fit: BoxFit.fill))));
      await t.pump(const Duration(milliseconds: 900));
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('shots/qr-$tag-before.png'));
    });
  }
}
