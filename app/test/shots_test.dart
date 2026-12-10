import 'dart:typed_data';
import 'package:scouts_app/screens.dart';
import 'package:scouts_app/site_tokens.dart';
import 'dart:ui' as ui;
import 'package:cached_network_image/cached_network_image.dart';
import 'package:image/image.dart' as img;
import 'package:scouts_app/crop.dart';
import 'package:scouts_app/card_export.dart';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:scouts_app/data.dart';
import 'package:scouts_app/main.dart';
import 'package:scouts_app/qr.dart';
import 'package:scouts_app/dash.dart';
import 'package:scouts_app/rec_box.dart';
import 'package:image_picker/image_picker.dart';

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
final themeCtl = SiteThemeCtl();
Widget app(Widget home) => MaterialApp(
      debugShowCheckedModeBanner: false,
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar')],
      localizationsDelegates: const [GlobalMaterialLocalizations.delegate, GlobalWidgetsLocalizations.delegate, GlobalCupertinoLocalizations.delegate],
      theme: ThemeData(fontFamily: 'Kufi', colorScheme: ColorScheme.fromSeed(seedColor: navy), useMaterial3: true),
      home: home,
      builder: (c, w) => Site(ctl: themeCtl, child: SiteBackground(child: MediaQuery(data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(textScale)), child: w!))),
    );

AppData demo(String role) {
  final now = DateTime.now().millisecondsSinceEpoch;
  return AppData.demo(
    {'n': 'مريم جرجس', 's': 'k', 'g': 'f', 'r': role, 'code': 'SC-1042', 'tok': 'aB3dE5gH7jK9mN2pQ4rS6tUv'},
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
  /* the cached network image asks the platform for a cache dir; the test has no
     plugins, so answer it with the temp dir instead of blowing up */
  setUpAll(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (call) async => Directory.systemTemp.path,
    );
  });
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
  testWidgets('scanner', (t) async {
    t.view.physicalSize = const Size(360, 740) * 2;
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    await t.pumpWidget(app(QrScanPage(fakeCamera: Container(color: const Color(0xFF3B3F46)))));
    await t.pump(const Duration(milliseconds: 900));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('shots/scanner.png'));
  });
  for (final role in ['member', 'super']) {
    testWidgets('profile $role', (t) async {
      t.view.physicalSize = const Size(360, 740) * 2;
      t.view.devicePixelRatio = 2;
      addTearDown(t.view.reset);
      await t.pumpWidget(app(Shell(me: const {}, preset: demo(role))));
      await t.pump(const Duration(milliseconds: 500));
      await t.tap(find.text('حسابي').last);
      await t.pump(const Duration(seconds: 1));
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('shots/prof-$role.png'));
      await t.drag(find.byType(CustomScrollView).last, const Offset(0, -600));
      await t.pump(const Duration(seconds: 1));
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('shots/prof-$role-b.png'));
    });
  }
  testWidgets('dash panels', (t) async {
    t.view.physicalSize = const Size(360, 740) * 2;
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    final now = DateTime.now().millisecondsSinceEpoch;
    final ms = [
      {'uid': 'u1', 'n': 'TESTER مالك تجريبي', 's': 'all', 'g': 'm', 'r': 'owner', 'code': 'SC-0001', 'bd': '2010-01-01', 'phone': '01000000001', 'tok': 'aB3dE5gH7jK9mN2pQ4rS6tUv', 'ts': now},
      {'uid': 'u2', 'n': 'TESTER عضو كشافة', 's': 'k', 'g': 'm', 'r': 'member', 'code': 'SC-9202', 'bd': '2012-05-05', 'phone': '', 'ts': now - 5},
      {'uid': 'u3', 'n': 'TESTER قائد كشافة', 's': 'k', 'g': 'm', 'r': 'stage', 'code': 'SC-9201', 'bd': '2012-05-05', 'phone': '', 'tok': 'xB3dE5gH7jK9mN2pQ4rS6tUv', 'ts': now - 9},
    ];
    for (final e in [[0, 'ov'], [1, 'members'], [2, 'posts'], [3, 'library'], [4, 'admins']]) {
      await t.pumpWidget(app(DashPage((demo('super')..me['g']='m'), key: ValueKey(e[1]), previewMembers: ms, initialTab: e[0] as int)));
      await t.pump(const Duration(milliseconds: 600));
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('shots/dash-${e[1]}.png'));
    }
    await t.pumpWidget(app(DashPage((demo('super')..me['g']='m'), previewMembers: ms)));
    await t.pump(const Duration(milliseconds: 300));
    await t.tap(find.byIcon(Icons.menu_rounded));
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    expect(find.text('رجوع للتطبيق'),findsOneWidget);
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('shots/dash-drawer.png'));
  });
  testWidgets('member sheet', (t) async {
    /* tall enough for the whole sheet in one shot, so nothing hides below the fold */
    t.view.physicalSize = const Size(390, 1500) * 2;
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    final now = DateTime.now().millisecondsSinceEpoch;
    /* a plain member's sheet shows the guardian and notes blocks (fake data only) */
    final ms = [
      {'uid': 'u2', 'n': 'TESTER عضو كشافة', 's': 'k', 'g': 'm', 'r': 'member', 'code': 'SC-9202', 'bd': '2012-05-05', 'phone': '01000000000', 'dad': 'تجريبي', 'dadPh': '01000000002', 'mom': 'تجريبي', 'momPh': '01000000003', 'addr': 'شبرا الخيمة', 'notes': 'ملاحظة', 'join': '2024-01-05', 'ts': now - 5},
    ];
    await t.pumpWidget(app(DashPage((demo('super')..me['g'] = 'm'), previewMembers: ms, initialTab: 1)));
    await t.pump(const Duration(milliseconds: 600));
    await t.tap(find.text('TESTER عضو كشافة').first);
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    await t.pump(const Duration(milliseconds: 400));
    await t.pump(const Duration(milliseconds: 400));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('shots/member-sheet.png'));
  });
  testWidgets('new member form', (t) async {
    t.view.physicalSize = const Size(360, 900) * 2;
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    await t.pumpWidget(app(DashPage((demo('super')..me['g'] = 'm'), previewMembers: const [], initialTab: 1)));
    await t.pump(const Duration(milliseconds: 600));
    await t.tap(find.text('عضو جديد').first);
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    await t.pump(const Duration(milliseconds: 400));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('shots/new-member-form.png'));
  });
  testWidgets('admins panel 390', (t) async {
    t.view.physicalSize = const Size(390, 844) * 2;
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    final now = DateTime.now().millisecondsSinceEpoch;
    final ms = [
      {'uid': 'u1', 'n': 'TESTER مالك تجريبي', 's': 'all', 'g': 'm', 'r': 'owner', 'code': 'SC-0001', 'bd': '2010-01-01', 'phone': '01000000001', 'tok': 'aB3dE5gH7jK9mN2pQ4rS6tUv', 'ts': now},
      {'uid': 'u3', 'n': 'TESTER قائد كشافة', 's': 'k', 'g': 'm', 'r': 'stage', 'code': 'SC-9201', 'bd': '2012-05-05', 'phone': '01000000000', 'tok': 'xB3dE5gH7jK9mN2pQ4rS6tUv', 'ts': now - 9},
    ];
    await t.pumpWidget(app(DashPage((demo('super')..me['g'] = 'm'), previewMembers: ms, initialTab: 4)));
    await t.pump(const Duration(milliseconds: 700));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('shots/admins-390.png'));
  });
  testWidgets('admin sheet', (t) async {
    t.view.physicalSize = const Size(390, 1500) * 2;
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    final now = DateTime.now().millisecondsSinceEpoch;
    final ms = [
      {'uid': 'u3', 'n': 'TESTER قائد كشافة', 's': 'k', 'g': 'm', 'r': 'stage', 'code': 'SC-9201', 'bd': '2000-05-05', 'phone': '01000000000', 'addr': 'عنوان تجريبي', 'notes': 'ملاحظة', 'dad': 'تجريبي', 'dadPh': '01000000002', 'ts': now},
    ];
    await t.pumpWidget(app(DashPage((demo('super')..me['g'] = 'm'), previewMembers: ms, initialTab: 4)));
    await t.pump(const Duration(milliseconds: 700));
    await t.tap(find.text('الكارت').first);
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    await t.pump(const Duration(milliseconds: 400));
    await t.pump(const Duration(milliseconds: 400));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('shots/admin-sheet.png'));
  });
  testWidgets('library empty', (t) async {
    t.view.physicalSize = const Size(390, 844) * 2;
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    final empty = AppData.demo({'n': 'مريم جرجس', 's': 'k', 'g': 'f', 'r': 'member', 'code': 'SC-1042'}, const [], const []);
    await t.pumpWidget(app(Shell(me: const {}, preset: empty)));
    await t.pump(const Duration(milliseconds: 500));
    await t.tap(find.descendant(of: find.byType(NavBar), matching: find.text('المكتبة')));
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('shots/library-empty.png'));
  });
  testWidgets('crop and card export', (t) async {
    t.view.physicalSize=const Size(360,740)*2;t.view.devicePixelRatio=2;addTearDown(t.view.reset);
    final source=img.Image(width:600,height:400);
    img.fill(source,color:img.ColorRgb8(230,190,80));
    img.fillRect(source,x1:220,y1:70,x2:380,y2:300,color:img.ColorRgb8(70,55,140));
    final frame=(await t.runAsync(() async {final codec=await ui.instantiateImageCodec(Uint8List.fromList(img.encodePng(source)));return codec.getNextFrame();}))!;
    await t.pumpWidget(app(Scaffold(body:PhotoCrop(image:frame.image,source:source))));await t.pump();
    await expectLater(find.byType(MaterialApp),matchesGoldenFile('shots/crop.png'));
    await t.drag(find.byType(GestureDetector).first,const Offset(30,10));await t.pump();
    final slider=t.widget<Slider>(find.byType(Slider));slider.onChanged!(2);await t.pump();
    expect(t.widget<Slider>(find.byType(Slider)).value,2);
    await t.pumpWidget(app(Scaffold(body:Center(child:MembershipExportCard(member:{'n':'مريم جرجس','s':'k','g':'f','r':'stage','bd':'2010-09-19','code':'SC-1042','tok':'aB3dE5gH7jK9mN2pQ4rS6tUv'},data:demo('super'))))));
    await t.pump(const Duration(milliseconds:400));
    await expectLater(find.byType(MaterialApp),matchesGoldenFile('shots/export-card.png'));
  });

  AppData emptyDemo() => AppData.demo({'n': 'TESTER مالك تجريبي', 's': 'k', 'g': 'm', 'r': 'super', 'code': 'SC-0001', 'tok': 'aB3dE5gH7jK9mN2pQ4rS6tUv'}, [], []);
  testWidgets('overview redesign 390', (t) async {
    t.view.physicalSize = const Size(390, 1500) * 2;
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    final now = DateTime.now().millisecondsSinceEpoch;
    final ms = [
      {'uid': 'u1', 'n': 'TESTER مالك تجريبي', 's': 'all', 'g': 'm', 'r': 'owner', 'code': 'SC-0001', 'bd': '2010-01-01', 'phone': '01000000001', 'tok': 'aB3dE5gH7jK9mN2pQ4rS6tUv', 'ts': now},
    ];
    themeCtl.dark = true;
    await t.pumpWidget(app(DashPage(emptyDemo(), previewMembers: const [], initialTab: 0)));
    await t.pump(const Duration(milliseconds: 700));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('shots/ov-empty-dark.png'));
    themeCtl.dark = false; themeCtl.notifyListeners();
    await t.pump(const Duration(seconds: 1));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('shots/ov-empty-light.png'));
    await t.pumpWidget(app(DashPage(demo('super')..me['g'] = 'm', key: const ValueKey('full'), previewMembers: ms, initialTab: 0)));
    await t.pump(const Duration(milliseconds: 700));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('shots/ov-full-light.png'));
  });
  testWidgets('audience picker 390', (t) async {
    t.view.physicalSize = const Size(390, 1500) * 2;
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    await t.pumpWidget(app(DashPage(demo('super')..me['g'] = 'm', previewMembers: const [], initialTab: 0)));
    await t.pump(const Duration(milliseconds: 700));
    themeCtl.dark = true;
    await t.tap(find.text('خبر جديد').first, warnIfMissed: false);
    await t.pump(const Duration(seconds: 1));
    await t.tap(find.text('أشبال').last);
    await t.pump(const Duration(milliseconds: 400));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('shots/aud-picker.png'));
  });
  testWidgets('member empty tabs 390', (t) async {
    t.view.physicalSize = const Size(390, 760) * 2;
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    final e = AppData.demo({'n': 'TESTER', 's': 'k', 'g': 'm', 'r': 'member', 'code': 'SC-1', 'tok': 'x'}, [], []);
    await t.pumpWidget(app(Scaffold(backgroundColor: Colors.transparent, body: HomeTab(e, (_) {}))));
    await t.pump(const Duration(milliseconds: 600));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('shots/m-home-empty.png'));
    await t.pumpWidget(app(Scaffold(backgroundColor: Colors.transparent, body: NewsTab(e))));
    await t.pump(const Duration(milliseconds: 600));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('shots/m-news-empty.png'));
  });

  testWidgets('hide-empty shots', (t) async {
    t.view.physicalSize = const Size(390, 760) * 2;
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    final now = DateTime.now().millisecondsSinceEpoch;
    final e = AppData.demo({'n': 'TESTER', 's': 'k', 'g': 'm', 'r': 'member', 'code': 'SC-1', 'tok': 'x'}, [], []);
    final onlyNews = AppData.demo({'n': 'TESTER', 's': 'k', 'g': 'm', 'r': 'member', 'code': 'SC-1', 'tok': 'x'}, [Post(id: 'p1', title: 'رحلة المعسكر الصيفي', body: 'التسجيل مفتوح لحد آخر الشهر.', by: 'قائد المرحلة', ts: now, pin: 1)], []);
    for (final dark in [true, false]) {
      themeCtl.dark = dark;
      final k = dark ? 'dark' : 'light';
      for (final x in [['all-empty', e], ['news-only', onlyNews]]) {
        await t.pumpWidget(app(Scaffold(backgroundColor: Colors.transparent, body: HomeTab(x[1] as AppData, (_) {}))));
        await t.pump(const Duration(milliseconds: 600));
        await expectLater(find.byType(MaterialApp), matchesGoldenFile('shots/h-${x[0]}-$k.png'));
      }
      await t.pumpWidget(app(DashPage(AppData.demo({'n': 'TESTER مالك تجريبي', 's': 'k', 'g': 'm', 'r': 'super', 'code': 'SC-0001', 'tok': 'x'}, [], []), key: ValueKey('o$k'), previewMembers: const [], initialTab: 0)));
      await t.pump(const Duration(milliseconds: 700));
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('shots/h-admin-empty-$k.png'));
    }
    themeCtl.dark = true;
  });

  for (final f in [['خبر جديد', 'news'], ['ملف جديد', 'file'], ['فيديو جديد', 'video'], ['صوتية جديدة', 'audio']]) {
    testWidgets('dialog ${f[1]}', (t) async {
      t.view.physicalSize = const Size(390, 1500) * 2;
      t.view.devicePixelRatio = 2;
      addTearDown(t.view.reset);
      themeCtl.dark = true;
      await t.pumpWidget(app(DashPage(demo('super')..me['g'] = 'm', previewMembers: const [], initialTab: 0)));
      await t.pump(const Duration(milliseconds: 700));
      await t.tap(find.text(f[0]).first, warnIfMissed: false);
      await t.pump(const Duration(seconds: 1));
      await t.pump(const Duration(seconds: 1));
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('shots/dlg-${f[1]}.png'));
    });
  }
  testWidgets('lib save stays open and shows the error', (t) async {
    t.view.physicalSize = const Size(390, 1500) * 2;
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    themeCtl.dark = true;
    await t.pumpWidget(app(DashPage(demo('super')..me['g'] = 'm', previewMembers: const [], initialTab: 0)));
    await t.pump(const Duration(milliseconds: 700));
    await t.tap(find.text('ملف جديد').first, warnIfMissed: false);
    await t.pump(const Duration(seconds: 1));
    /* no name, nothing uploaded: the dialog must stay and say why */
    await t.tap(find.text('احفظ'), warnIfMissed: false);
    await t.pump(const Duration(milliseconds: 400));
    expect(find.text('اكتب اسم الملف'), findsOneWidget);
    expect(find.text('ارفع ملف من الموبايل'), findsOneWidget);
    await t.enterText(find.byType(TextField).first, 'ملف تجريبي');
    await t.pump(const Duration(milliseconds: 200));
    await t.tap(find.text('احفظ'), warnIfMissed: false);
    await t.pump(const Duration(milliseconds: 400));
    expect(find.text('ارفع الملف الأول'), findsOneWidget);
    expect(find.text('إلغاء'), findsOneWidget);
  });

  testWidgets('dialog stage admin', (t) async {
    t.view.physicalSize = const Size(390, 1500) * 2;
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    themeCtl.dark = true;
    await t.pumpWidget(app(DashPage(demo('stage')..me['g'] = 'm', previewMembers: const [], initialTab: 0)));
    await t.pump(const Duration(milliseconds: 700));
    await t.tap(find.text('صوتية جديدة').first, warnIfMissed: false);
    await t.pump(const Duration(seconds: 1));
    await t.pump(const Duration(seconds: 1));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('shots/dlg-stage-audio.png'));
  });

  testWidgets('news with images', (t) async {
    t.view.physicalSize = const Size(390, 1400) * 2;
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    themeCtl.dark = true;
    final urls = ['https://res.cloudinary.com/btzuhvgh/image/upload/t1.jpg', 'https://res.cloudinary.com/btzuhvgh/image/upload/t2.jpg', 'https://res.cloudinary.com/btzuhvgh/image/upload/t3.jpg'];
    final cols = [[0x5A, 0x49, 0xC9], [0xC9, 0xA2, 0x4A], [0x2D, 0x8A, 0x6E]];
    final sizes = [[800, 600], [600, 800], [800, 600]];
    await t.runAsync(() async {
      for (var i = 0; i < 3; i++) {
        final im = img.Image(width: sizes[i][0], height: sizes[i][1]);
        img.fill(im, color: img.ColorRgb8(cols[i][0], cols[i][1], cols[i][2]));
        img.fillCircle(im, x: sizes[i][0] ~/ 2, y: sizes[i][1] ~/ 2, radius: 120, color: img.ColorRgb8(255, 255, 255));
        final codec = await ui.instantiateImageCodec(Uint8List.fromList(img.encodePng(im)));
        final fr = await codec.getNextFrame();
        PaintingBinding.instance.imageCache.putIfAbsent(CachedNetworkImageProvider(urls[i]), () => OneFrameImageStreamCompleter(Future.value(ImageInfo(image: fr.image))));
      }
    });
    final now = DateTime.now().millisecondsSinceEpoch;
    final d = AppData.demo({'n': 'TESTER', 's': 'k', 'g': 'm', 'r': 'member', 'code': 'SC-1', 'tok': 'x'}, [
      Post(id: 'p1', title: 'رحلة المعسكر الصيفي', body: 'التسجيل مفتوح لحد آخر الشهر.', by: 'قائد المرحلة', ts: now, pin: 1, media: [Media('image', urls[0])]),
      Post(id: 'p2', title: 'صور من آخر خروج', body: 'لحظات حلوة من الخروج.', by: 'قائد المرحلة', ts: now - 9, pin: 1, media: [for (final u in urls) Media('image', u)]),
    ], []);
    await t.pumpWidget(app(Scaffold(backgroundColor: Colors.transparent, body: NewsTab(d))));
    await t.pump(const Duration(seconds: 1));
    await t.pump(const Duration(seconds: 1));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('shots/news-images.png'));
  });


  /* ---- the recorder and the camera, driven by fakes so the states can be shot without a device ---- */
  testWidgets('rec audio idle', (t) async {
    t.view.physicalSize = const Size(390, 1500) * 2;
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    themeCtl.dark = true;
    await t.pumpWidget(app(DashPage(demo('super')..me['g'] = 'm', previewMembers: const [], initialTab: 0, recEngine: FakeRec())));
    await t.pump(const Duration(milliseconds: 700));
    await t.tap(find.text('صوتية جديدة').first, warnIfMissed: false);
    await t.pump(const Duration(seconds: 1));
    await t.pump(const Duration(seconds: 1));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('shots/rec-idle.png'));
  });

  testWidgets('rec audio live', (t) async {
    t.view.physicalSize = const Size(390, 1500) * 2;
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    themeCtl.dark = true;
    await t.pumpWidget(app(DashPage(demo('super')..me['g'] = 'm', previewMembers: const [], initialTab: 0, recEngine: FakeRec())));
    await t.pump(const Duration(milliseconds: 700));
    await t.tap(find.text('صوتية جديدة').first, warnIfMissed: false);
    await t.pump(const Duration(seconds: 1));
    await t.pump(const Duration(seconds: 1));
    await t.tap(find.byIcon(Icons.mic_none_rounded).last, warnIfMissed: false);
    await t.pump(const Duration(milliseconds: 200));
    await t.pump(const Duration(seconds: 7));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('shots/rec-live.png'));
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 1));
  });

  testWidgets('rec audio live light', (t) async {
    t.view.physicalSize = const Size(390, 1500) * 2;
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    themeCtl.dark = false;
    await t.pumpWidget(app(DashPage(demo('super')..me['g'] = 'm', previewMembers: const [], initialTab: 0, recEngine: FakeRec())));
    await t.pump(const Duration(milliseconds: 700));
    await t.tap(find.text('صوتية جديدة').first, warnIfMissed: false);
    await t.pump(const Duration(seconds: 1));
    await t.pump(const Duration(seconds: 1));
    await t.tap(find.byIcon(Icons.mic_none_rounded).last, warnIfMissed: false);
    await t.pump(const Duration(milliseconds: 200));
    await t.pump(const Duration(seconds: 7));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('shots/rec-live-light.png'));
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 1));
  });

  testWidgets('rec audio done', (t) async {
    t.view.physicalSize = const Size(390, 1500) * 2;
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    themeCtl.dark = true;
    await t.pumpWidget(app(DashPage(demo('super')..me['g'] = 'm', previewMembers: const [], initialTab: 0, recEngine: FakeRec())));
    await t.pump(const Duration(milliseconds: 700));
    await t.tap(find.text('صوتية جديدة').first, warnIfMissed: false);
    await t.pump(const Duration(seconds: 1));
    await t.pump(const Duration(seconds: 1));
    await t.tap(find.byIcon(Icons.mic_none_rounded).last, warnIfMissed: false);
    await t.pump(const Duration(milliseconds: 200));
    await t.pump(const Duration(seconds: 9));
    await t.tap(find.byIcon(Icons.stop_rounded), warnIfMissed: false);
    await t.pump(const Duration(milliseconds: 300));
    await t.pump(const Duration(seconds: 1));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('shots/rec-done.png'));
  });

  testWidgets('cap video done', (t) async {
    t.view.physicalSize = const Size(390, 1500) * 2;
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    themeCtl.dark = true;
    await t.pumpWidget(app(DashPage(demo('super')..me['g'] = 'm', previewMembers: const [], initialTab: 0, camPick: fakeCam)));
    await t.pump(const Duration(milliseconds: 700));
    await t.tap(find.text('فيديو جديد').first, warnIfMissed: false);
    await t.pump(const Duration(seconds: 1));
    await t.pump(const Duration(seconds: 1));
    await t.tap(find.byIcon(Icons.videocam_rounded), warnIfMissed: false);
    await t.pump(const Duration(milliseconds: 400));
    await t.pump(const Duration(seconds: 1));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('shots/cap-video.png'));
  });

  testWidgets('cap video empty', (t) async {
    t.view.physicalSize = const Size(390, 1500) * 2;
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    themeCtl.dark = true;
    await t.pumpWidget(app(DashPage(demo('super')..me['g'] = 'm', previewMembers: const [], initialTab: 0, camPick: fakeCam)));
    await t.pump(const Duration(milliseconds: 700));
    await t.tap(find.text('فيديو جديد').first, warnIfMissed: false);
    await t.pump(const Duration(seconds: 1));
    await t.pump(const Duration(seconds: 1));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('shots/cap-empty.png'));
  });


  testWidgets('rec audio done light', (t) async {
    t.view.physicalSize = const Size(390, 1500) * 2;
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    themeCtl.dark = false;
    await t.pumpWidget(app(DashPage(demo('super')..me['g'] = 'm', previewMembers: const [], initialTab: 0, recEngine: FakeRec())));
    await t.pump(const Duration(milliseconds: 700));
    await t.tap(find.text('صوتية جديدة').first, warnIfMissed: false);
    await t.pump(const Duration(seconds: 1));
    await t.pump(const Duration(seconds: 1));
    await t.tap(find.byIcon(Icons.mic_none_rounded).last, warnIfMissed: false);
    await t.pump(const Duration(milliseconds: 200));
    await t.pump(const Duration(seconds: 9));
    await t.tap(find.byIcon(Icons.stop_rounded), warnIfMissed: false);
    await t.pump(const Duration(milliseconds: 300));
    await t.pump(const Duration(seconds: 1));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('shots/rec-done-light.png'));
    themeCtl.dark = true;
  });

  testWidgets('cap video done light', (t) async {
    t.view.physicalSize = const Size(390, 1500) * 2;
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    themeCtl.dark = false;
    await t.pumpWidget(app(DashPage(demo('super')..me['g'] = 'm', previewMembers: const [], initialTab: 0, camPick: fakeCam)));
    await t.pump(const Duration(milliseconds: 700));
    await t.tap(find.text('فيديو جديد').first, warnIfMissed: false);
    await t.pump(const Duration(seconds: 1));
    await t.pump(const Duration(seconds: 1));
    await t.tap(find.byIcon(Icons.videocam_rounded), warnIfMissed: false);
    await t.pump(const Duration(milliseconds: 400));
    await t.pump(const Duration(seconds: 1));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('shots/cap-video-light.png'));
    themeCtl.dark = true;
  });
  testWidgets('dialog audio light', (t) async {
    t.view.physicalSize = const Size(390, 1500) * 2;
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    themeCtl.dark = false;
    await t.pumpWidget(app(DashPage(demo('super')..me['g'] = 'm', previewMembers: const [], initialTab: 0)));
    await t.pump(const Duration(milliseconds: 700));
    await t.tap(find.text('صوتية جديدة').first, warnIfMissed: false);
    await t.pump(const Duration(seconds: 1));
    await t.pump(const Duration(seconds: 1));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('shots/dlg-audio-light.png'));
    themeCtl.dark = true;
  });


  /* mockup only: the proposed video preview shape, not wired into the app */
  testWidgets('mock video player', (t) async {
    t.view.physicalSize = const Size(390, 1000) * 2;
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    themeCtl.dark = true;
    await t.pumpWidget(app(const Scaffold(backgroundColor: Colors.transparent, body: MockPlayer())));
    await t.pump(const Duration(milliseconds: 400));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('shots/mock-player.png'));
  });
}

/// the mic without a device: writes the take so the size line is real
class FakeRec implements RecEngine {
  String path = '';
  @override
  Future<bool> start(String p) async {
    path = p;
    File(p).writeAsBytesSync(List<int>.filled(320000, 7));
    return true;
  }

  @override
  Future<String?> stop() async => path;

  @override
  Future<void> dispose() async {}

}

/// the camera without a device
Future<XFile?> fakeCam() async {
  final p = '${Directory.systemTemp.path}/TESTER-take.mp4';
  final f = File(p).openSync(mode: FileMode.write);
  f.truncateSync(4404019);
  f.closeSync();
  return XFile(p);
}

/// mockup only, no app code: the clip is the player, its controls sit on it
class MockPlayer extends StatelessWidget {
  const MockPlayer({super.key});

  @override
  Widget build(BuildContext c) {
    final t = Site.of(c);
    final card = t.dark ? const Color(0xFF1B1633) : const Color(0xFFFFFDF8);
    Widget pill(String label, bool on) => Container(
          height: 38,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(99),
            color: on ? (t.dark ? const Color(0xFF6B5BE0) : navy) : (t.dark ? const Color(0x14FFFFFF) : const Color(0x0F2D2563)),
          ),
          child: Center(widthFactor: 1, heightFactor: 1, child: Text(label, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: on ? Colors.white : (t.dark ? const Color(0xFFE6E2FF) : navy)))),
        );
    Widget field(String text) => Container(
          height: 48,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          alignment: AlignmentDirectional.centerStart,
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(14), color: t.dark ? const Color(0x12FFFFFF) : const Color(0x0D2D2563)),
          child: Text(text, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: t.heading)),
        );
    Widget corner(IconData i) => Container(width: 32, height: 32, decoration: const BoxDecoration(color: Color(0x8C000000), shape: BoxShape.circle), child: Icon(i, size: 17, color: Colors.white));
    return Center(
      child: Container(
        width: 330,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(22)),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Row(children: [
            Container(width: 28, height: 28, decoration: BoxDecoration(color: t.dark ? const Color(0x14FFFFFF) : const Color(0x0F2D2563), shape: BoxShape.circle), child: Icon(Icons.close_rounded, size: 16, color: t.heading)),
            const Spacer(),
            Text('فيديو جديد', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: t.heading)),
          ]),
          const SizedBox(height: 14),
          field('TESTER-take'),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: AspectRatio(
              aspectRatio: 16 / 9,
              child: Stack(children: [
                const Positioned.fill(child: ColoredBox(color: Color(0xFF141024), child: Center(child: Icon(Icons.videocam_rounded, size: 30, color: Color(0x33FFFFFF))))),
                Center(child: Container(width: 56, height: 56, decoration: const BoxDecoration(color: Color(0x73000000), shape: BoxShape.circle), child: const Icon(Icons.play_arrow_rounded, size: 32, color: Colors.white))),
                PositionedDirectional(top: 8, start: 8, child: corner(Icons.delete_outline_rounded)),
                PositionedDirectional(
                  top: 8,
                  end: 8,
                  child: Container(
                    height: 30,
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    decoration: BoxDecoration(color: const Color(0x8C000000), borderRadius: BorderRadius.circular(99)),
                    child: Row(mainAxisSize: MainAxisSize.min, children: const [
                      Icon(Icons.videocam_rounded, size: 14, color: Colors.white),
                      SizedBox(width: 5),
                      Text('صوّر تاني', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Colors.white)),
                    ]),
                  ),
                ),
                PositionedDirectional(
                  start: 0,
                  end: 0,
                  bottom: 0,
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(10, 16, 10, 8),
                    decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x00000000), Color(0xB3000000)])),
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      Stack(alignment: AlignmentDirectional.centerStart, children: [
                        Container(height: 3, decoration: BoxDecoration(color: const Color(0x4DFFFFFF), borderRadius: BorderRadius.circular(2))),
                        FractionallySizedBox(widthFactor: 0.35, alignment: AlignmentDirectional.centerStart, child: Container(height: 3, decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(2)))),
                      ]),
                      const SizedBox(height: 6),
                      Row(children: [Text('\u20660:04 / 0:12\u2069', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: Colors.white.withAlpha(235)))]),
                    ]),
                  ),
                ),
              ]),
            ),
          ),
          const SizedBox(height: 8),
          Align(alignment: AlignmentDirectional.centerStart, child: Text('\u2066TESTER-take.mp4 · 4.2 MB · 0:12\u2069', style: TextStyle(fontSize: 11.5, color: t.muted))),
          const SizedBox(height: 12),
          Align(alignment: AlignmentDirectional.centerStart, child: Text('لمين', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: t.muted))),
          const SizedBox(height: 8),
          SizedBox(width: double.infinity, child: Wrap(spacing: 8, runSpacing: 8, children: [pill('الكل', true), pill('أشيال', false), pill('كشافة', false), pill('متقدم', false), pill('الأدمنز', false)])),
          const SizedBox(height: 6),
          Row(children: [const Spacer(), Text('تثبيت في الرئيسية', style: TextStyle(fontSize: 14, color: t.heading)), const SizedBox(width: 8), Switch(value: false, onChanged: (_) {})]),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(child: Container(height: 46, alignment: Alignment.center, decoration: BoxDecoration(color: t.dark ? const Color(0xFF6B5BE0) : navy, borderRadius: BorderRadius.circular(14)), child: const Text('احفظ', style: TextStyle(fontWeight: FontWeight.w800, color: Colors.white)))),
            const SizedBox(width: 10),
            Expanded(child: Container(height: 46, alignment: Alignment.center, decoration: BoxDecoration(borderRadius: BorderRadius.circular(14), border: Border.all(color: t.dark ? const Color(0x2EFFFFFF) : const Color(0x1F2D2563))), child: Text('إلغاء', style: TextStyle(fontWeight: FontWeight.w700, color: t.heading)))),
          ]),
        ]),
      ),
    );
  }
}
