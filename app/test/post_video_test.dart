import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:scouts_app/data.dart';
import 'package:scouts_app/main.dart';
import 'package:scouts_app/screens.dart';
import 'package:scouts_app/site_tokens.dart';
import 'package:scouts_app/video_page.dart';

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

Widget app(Widget home) => MaterialApp(
      debugShowCheckedModeBanner: false,
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar')],
      localizationsDelegates: const [GlobalMaterialLocalizations.delegate, GlobalWidgetsLocalizations.delegate, GlobalCupertinoLocalizations.delegate],
      theme: ThemeData(fontFamily: 'Kufi', colorScheme: ColorScheme.fromSeed(seedColor: navy), useMaterial3: true),
      home: home,
      builder: (c, w) => Site(ctl: SiteThemeCtl(), child: SiteBackground(child: w!)),
    );

void main() {
  setUpAll(loadFonts);
  setUpAll(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (call) async => Directory.systemTemp.path,
    );
  });

  testWidgets('tapping the video card in a post opens the player', (t) async {
    t.view.physicalSize = const Size(390, 844) * 2;
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    final p = Post(
      id: 'TESTER-post',
      title: 'فيديو تجربة',
      body: 'منشور فيه فيديو',
      by: 'قائد المرحلة',
      ts: DateTime.now().millisecondsSinceEpoch,
      media: [Media('video', 'https://res.cloudinary.com/btzuhvgh/video/upload/v1/scouts/TESTER.mp4')],
    );
    await t.pumpWidget(app(Scaffold(body: SingleChildScrollView(child: NewsCard(p, 'كشافة', full: true)))));
    await t.pump(const Duration(milliseconds: 300));
    expect(find.byIcon(Icons.play_circle_outline), findsOneWidget);
    await t.tap(find.byIcon(Icons.play_circle_outline));
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    expect(find.byType(VideoPage), findsOneWidget);
    await t.pump(const Duration(seconds: 1));
  });
}
