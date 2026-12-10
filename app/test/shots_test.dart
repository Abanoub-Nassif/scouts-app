import 'package:scouts_app/site_tokens.dart';
import 'dart:ui' as ui;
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
      builder: (c, w) => SiteBackground(child: MediaQuery(data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(textScale)), child: w!)),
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
}
