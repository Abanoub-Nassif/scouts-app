import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:scouts_app/audio_page.dart';
import 'package:scouts_app/data.dart';
import 'package:scouts_app/main.dart';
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

Widget app(Widget home) => MaterialApp(
      debugShowCheckedModeBanner: false,
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar')],
      localizationsDelegates: const [GlobalMaterialLocalizations.delegate, GlobalWidgetsLocalizations.delegate, GlobalCupertinoLocalizations.delegate],
      theme: ThemeData(fontFamily: 'Kufi', colorScheme: ColorScheme.fromSeed(seedColor: navy), useMaterial3: true),
      home: home,
      builder: (c, w) => Site(ctl: themeCtl, child: SiteBackground(child: w!)),
    );

void main() {
  setUpAll(loadFonts);
  setUpAll(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (call) async => Directory.systemTemp.path,
    );
  });

  for (final dark in [true, false]) {
    testWidgets('audio player ${dark ? 'dark' : 'light'}', (t) async {
      themeCtl.dark = dark;
      t.view.physicalSize = const Size(390, 844) * 2;
      t.view.devicePixelRatio = 2;
      addTearDown(t.view.reset);
      final l = LibItem(id: 'TESTER-audio', title: 'ترنيمة المعسكر', kind: 'audio', dur: '3:12', size: '4 MB', url: 'https://example.test/TESTER.mp3');
      await t.pumpWidget(app(AudioPage(l, 'كشافة')));
      await t.pump(const Duration(milliseconds: 300));
      await t.pump(const Duration(seconds: 1));
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('shots/audio-player-${dark ? 'dark' : 'light'}.png'));
    });
  }
  themeCtl.dark = true;
}
