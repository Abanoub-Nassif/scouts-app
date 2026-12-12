// Shots for the site's /download page: the real app screens, rendered by the app
// itself in demo mode (AppData.demo), dark theme, at a real phone size.
//   flutter test --update-goldens test/dl_shots_test.dart
// outputs app/test/shots/dl-{home,news,library,sheet}.png at 1080x2340 (360x780 @3).
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:scouts_app/data.dart';
import 'package:scouts_app/main.dart';
import 'package:scouts_app/screens.dart';
import 'package:scouts_app/site_tokens.dart';

Future<void> loadFonts() async {
  final l = FontLoader('Kufi');
  for (final f in ['400', '600', '700', '800']) {
    final p = File('assets/fonts/Kufi-$f.ttf');
    if (p.existsSync()) l.addFont(Future.value(ByteData.sublistView(p.readAsBytesSync())));
  }
  await l.load();
  final i = FontLoader('MaterialIcons');
  i.addFont(Future.value(ByteData.sublistView(File('${Platform.environment['HOME']}/w/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf').readAsBytesSync())));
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

AppData demo() {
  final now = DateTime.now().millisecondsSinceEpoch;
  return AppData.demo(
    {'n': 'ابانوب نصيف', 's': 'm', 'g': 'm', 'r': 'member', 'code': 'SC-1042', 'tok': 'aB3dE5gH7jK9mN2pQ4rS6tUv'},
    [
      Post(id: 'p1', title: 'رحلة المعسكر الصيفي', body: 'التسجيل مفتوح لحد آخر الشهر، ويا ريت كل الأعضاء يجهزوا الأوراق المطلوبة.', by: 'قائد المرحلة', ts: now - 3600000, pin: 1),
      Post(id: 'p2', title: 'اجتماع الجمعة', body: 'اجتماع الكشافة الساعة ٥ العصر في الكنيسة، الزي الكشفي كامل.', by: 'قائد المرحلة', ts: now - 90000000, pin: 1),
      Post(id: 'p3', title: 'نتيجة مسابقة الإشارات', body: 'مبروك لفريق النسور، وشكراً لكل المشاركين.', by: 'قائد المرحلة', ts: now - 400000000),
      Post(id: 'p4', title: 'تدريب العقد والحبال', body: 'تدريب يوم السبت الصبح في فناء الكنيسة، هات معاك حبل الكشافة.', by: 'قائد المرحلة', ts: now - 600000000),
    ],
    [
      LibItem(id: 'l1', title: 'دليل الإسعافات الأولية', kind: 'pdf', size: '2.4 MB', pages: 18, pin: 1, col: 0, ts: now),
      LibItem(id: 'l2', title: 'فيديو العقد والحبال', kind: 'video', dur: '5:40', size: '38 MB', pin: 1, col: 1, ts: now - 1),
      LibItem(id: 'l3', title: 'قوانين الكشافة', kind: 'pdf', size: '800 KB', pages: 6, col: 2, ts: now - 2),
      LibItem(id: 'l4', title: 'حفل عيد الكشافة', kind: 'video', dur: '12:30', size: '64 MB', col: 3, ts: now - 3),
      LibItem(id: 'l5', title: 'ترنيمة المعسكر', kind: 'audio', dur: '3:12', size: '4 MB', col: 0, ts: now - 4),
      LibItem(id: 'l6', title: 'ترانيم المخيم', kind: 'audio', dur: '2:05', size: '3 MB', col: 1, ts: now - 5),
    ],
  );
}

void main() {
  setUpAll(loadFonts);
  setUpAll(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (call) async => Directory.systemTemp.path,
    );
  });

  testWidgets('download page shots', (t) async {
    // 360 x 780 logical at 3x = 1080 x 2340, the screen of a normal 6.1" android phone
    t.view.physicalSize = const Size(360, 780) * 3;
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    themeCtl.dark = true;

    Future<void> settle() async {
      for (var k = 0; k < 6; k++) {
        await t.pump(const Duration(milliseconds: 250));
      }
    }

    await t.pumpWidget(app(Shell(me: const {}, preset: demo())));
    await settle();
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('shots/dl-home.png'));

    for (final e in [[1, 'news'], [2, 'library']]) {
      await t.tap(find.text(['الرئيسية', 'الأخبار', 'المكتبة'][e[0] as int] as String).last);
      await settle();
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('shots/dl-${e[1]}.png'));
    }

    // the library's new "نوع المحتوى" panel, open
    await t.tap(find.text('نوع المحتوى').last);
    await settle();
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('shots/dl-sheet.png'));
  });
}
