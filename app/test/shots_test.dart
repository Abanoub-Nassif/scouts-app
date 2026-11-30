import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:scouts_app/data.dart';
import 'package:scouts_app/main.dart';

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

double textScale = 1.0;
Widget app(Widget home) => MaterialApp(
      debugShowCheckedModeBanner: false,
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar')],
      localizationsDelegates: const [GlobalMaterialLocalizations.delegate, GlobalWidgetsLocalizations.delegate, GlobalCupertinoLocalizations.delegate],
      theme: ThemeData(fontFamily: 'Kufi', colorScheme: ColorScheme.fromSeed(seedColor: navy), useMaterial3: true),
      home: home,
      builder: (c, w) => MediaQuery(data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(textScale)), child: w!),
    );

AppData demo(String role) {
  final now = DateTime.now().millisecondsSinceEpoch;
  return AppData.demo(
    {'n': 'مريم جرجس', 's': 'k', 'g': 'f', 'r': role, 'code': 'SC-1042'},
    [
      Post(id: 'p1', title: 'رحلة المعسكر الصيفي', body: 'التسجيل مفتوح لحد آخر الشهر، ويا ريت كل الأعضاء يجهزوا الأوراق المطلوبة.', by: 'قائد المرحلة', ts: now - 3600000, pin: 1),
      Post(id: 'p2', title: 'اجتماع الجمعة', body: 'اجتماع الكشافة الساعة ٥ العصر في الكنيسة، الزي الكشفي كامل.', by: 'قائد المرحلة', ts: now - 90000000, pin: 1),
      Post(id: 'p3', title: 'نتيجة مسابقة الإشارات', body: 'مبروك لفريق النسور، وشكراً لكل المشاركين.', by: 'قائد المرحلة', ts: now - 400000000),
    ],
    [
      LibItem(id: 'l1', title: 'دليل الإسعافات الأولية', kind: 'pdf', size: '2.4 MB', pages: 18, pin: 1, ts: now),
      LibItem(id: 'l2', title: 'ترنيمة المعسكر', kind: 'audio', dur: '3:12', size: '4 MB', pin: 0, ts: now - 1),
      LibItem(id: 'l3', title: 'فيديو العقد والحبال', kind: 'video', dur: '5:40', size: '38 MB', pin: 1, ts: now - 2),
      LibItem(id: 'l4', title: 'قوانين الكشافة', kind: 'pdf', size: '800 KB', pages: 6, ts: now - 3),
    ],
  );
}

void main() {
  testWidgets('nav pill', (t) async {
    t.view.physicalSize = const Size(360, 200) * 3;
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    for (final k in [2]) {
      await t.pumpWidget(app(Scaffold(backgroundColor: const Color(0xFFF2E3C0), bottomNavigationBar: NavBar(index: k, onTap: (_) {}))));
      await t.pump(const Duration(seconds: 1));
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('shots/nav-$k.png'));
    }
  });

  testWidgets('big text 1.5x', (t) async {
    textScale = 1.5;
    t.view.physicalSize = const Size(360, 740) * 2;
    t.view.devicePixelRatio = 2;
    addTearDown(() { t.view.reset(); textScale = 1.0; });
    for (final e in [[0, 'home'], [1, 'news'], [2, 'library'], [3, 'profile']]) {
      await t.pumpWidget(app(Shell(me: const {}, preset: demo('member'))));
      await t.pump(const Duration(milliseconds: 500));
      await t.tap(find.text(['الرئيسية', 'الأخبار', 'المكتبة', 'حسابي'][e[0] as int]).last);
      await t.pump(const Duration(seconds: 1));
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('shots/big-${e[1]}.png'));
    }
  });

  setUpAll(loadFonts);
  for (final size in [const Size(360, 740), const Size(320, 640)]) {
    final tag = '${size.width.toInt()}';
    testWidgets('screens $tag', (t) async {
      t.view.physicalSize = size * 2;
      t.view.devicePixelRatio = 2;
      addTearDown(t.view.reset);
      await t.pumpWidget(app(const LoginHome()));
      await t.pump(const Duration(seconds: 1));
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('shots/login-$tag.png'));
      for (final e in [[0, 'home'], [1, 'news'], [2, 'library'], [3, 'profile']]) {
        await t.pumpWidget(app(Shell(me: const {}, preset: demo('member'))));
        await t.pump(const Duration(milliseconds: 500));
        final labels = ['الرئيسية', 'الأخبار', 'المكتبة', 'حسابي'];
        await t.tap(find.text(labels[e[0] as int]).last);
        await t.pump(const Duration(seconds: 1));
        await expectLater(find.byType(MaterialApp), matchesGoldenFile('shots/${e[1]}-$tag.png'));
      }
    });
  }
}
