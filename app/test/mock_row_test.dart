import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:scouts_app/main.dart';
import 'package:scouts_app/rec_box.dart';
import 'package:scouts_app/site_tokens.dart';

Future<void> loadFonts() async {
  final l = FontLoader('Kufi');
  for (final f in ['400', '600', '700']) {
    l.addFont(Future.value(ByteData.sublistView(File('assets/fonts/Kufi-$f.ttf').readAsBytesSync())));
  }
  await l.load();
  final i = FontLoader('MaterialIcons');
  i.addFont(Future.value(ByteData.sublistView(File('${Platform.environment['HOME']}/w/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf').readAsBytesSync())));
  await i.load();
}

final themeCtl = SiteThemeCtl();

void main() {
  setUpAll(loadFonts);
  testWidgets('mock action rows', (t) async {
    t.view.physicalSize = const Size(1230, 460) * 2;
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    themeCtl.dark = true;
    Widget upload(String label, [IconData ic = Icons.upload_file]) => OutlinedButton.icon(onPressed: () {}, icon: Icon(ic), label: Text(label));
    Widget panel(String label, Widget row) => Container(
          width: 390,
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 18),
          decoration: BoxDecoration(color: const Color(0xFF17132E), border: Border.all(color: const Color(0x33FFFFFF))),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(label, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Color(0xFF9A98B5))),
            const SizedBox(height: 12),
            row,
          ]),
        );
    await t.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar')],
      localizationsDelegates: const [GlobalMaterialLocalizations.delegate, GlobalWidgetsLocalizations.delegate, GlobalCupertinoLocalizations.delegate],
      theme: ThemeData(fontFamily: 'Kufi', colorScheme: ColorScheme.fromSeed(seedColor: navy), useMaterial3: true),
      home: Scaffold(
        backgroundColor: const Color(0xFF0F0C22),
        body: Builder(builder: (c) => Site(ctl: themeCtl, child: Directionality(textDirection: TextDirection.rtl, child: Center(child: Row(mainAxisSize: MainAxisSize.min, children: [
          panel('الصوت', RecBox(engine: _Fake(), next: upload('ارفع ملف من الموبايل'), onRecorded: (a, b, c, d) {})),
          const SizedBox(width: 24),
          panel('الفيديو', CapBox(picker: () async => null, next: upload('ارفع ملف من الموبايل'), onCaptured: (a, b, c, d) {})),
          const SizedBox(width: 24),
          panel('الخبر', Row(children: [
            const RoundBtn(icon: Icons.image_outlined, size: 68, tooltip: 'أضف صور'),
            const SizedBox(width: 14),
            Expanded(child: upload('أضف صور', Icons.add_photo_alternate_outlined)),
          ])),
        ]))))),
      ),
    ));
    await t.pump(const Duration(milliseconds: 400));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('shots/mock-rows.png'));
  });
}

class _Fake implements RecEngine {
  @override
  Future<bool> start(String p) async => true;
  @override
  Future<String?> stop() async => null;
  @override
  Future<void> dispose() async {}
}
