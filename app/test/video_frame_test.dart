import 'dart:async';
import 'dart:io';
import 'dart:ui' show Size;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:scouts_app/main.dart';
import 'package:scouts_app/rec_box.dart';
import 'package:scouts_app/site_tokens.dart';
import 'package:scouts_app/video_controls.dart';
import 'package:video_player_platform_interface/video_player_platform_interface.dart';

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

/// a phone camera that reports the clip's real shape, so the preview box can be checked
class FakeVid extends VideoPlayerPlatform {
  FakeVid(this.w, this.h);
  final double w, h;
  final _c = <int, StreamController<VideoEvent>>{};
  int _id = 0;

  @override
  Future<void> init() async {}

  @override
  Future<int?> create(DataSource dataSource) async {
    final id = ++_id;
    _c[id] = StreamController<VideoEvent>.broadcast();
    return id;
  }

  @override
  Stream<VideoEvent> videoEventsFor(int textureId) async* {
    yield VideoEvent(eventType: VideoEventType.initialized, duration: const Duration(seconds: 24), size: Size(w, h));
    yield* _c[textureId]!.stream;
  }

  @override
  Future<void> dispose(int textureId) async {
    await _c[textureId]?.close();
  }

  @override
  Future<void> setLooping(int textureId, bool looping) async {}
  @override
  Future<void> play(int textureId) async {}
  @override
  Future<void> pause(int textureId) async {}
  @override
  Future<void> setVolume(int textureId, double volume) async {}
  @override
  Future<void> setPlaybackSpeed(int textureId, double speed) async {}
  @override
  Future<void> seekTo(int textureId, Duration position) async {}
  @override
  Future<Duration> getPosition(int textureId) async => Duration.zero;
  @override
  Future<void> setMixWithOthers(bool mixWithOthers) async {}

  /// a stand-in for the clip's pixels: the real texture never renders in a widget test
  @override
  Widget buildView(int textureId) => Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF3A2E6B), Color(0xFF7B5F2E)]),
        ),
        child: const Center(child: Icon(Icons.videocam_rounded, size: 42, color: Color(0x55FFFFFF))),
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

  /// the real composer preview (CapBox) with a clip of the given shape
  Future<void> shot(WidgetTester t, {required double w, required double h, required bool dark, required String name}) async {
    VideoPlayerPlatform.instance = FakeVid(w, h);
    themeCtl.dark = dark;
    t.view.physicalSize = const Size(390, 844) * 2;
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    final picked = '${Directory.systemTemp.path}/TESTER-portrait.mp4';
    File(picked).writeAsBytesSync(List<int>.filled(4096, 7));
    await t.pumpWidget(app(Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.all(16), children: [
          CapBox(picker: () async => XFile(picked), onCaptured: (a, b, c, d) {}),
        ]),
      ),
    )));
    await t.pump(const Duration(milliseconds: 200));
    await t.tap(find.byIcon(Icons.video_file_outlined), warnIfMissed: false);
    await t.pump(const Duration(milliseconds: 300));
    await t.pump(const Duration(seconds: 1));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('shots/$name.png'));
  }

  testWidgets('cap preview portrait dark', (t) async {
    await shot(t, w: 720, h: 1280, dark: true, name: 'vid-portrait-dark');
    themeCtl.dark = true;
  });

  testWidgets('cap preview portrait light', (t) async {
    await shot(t, w: 720, h: 1280, dark: false, name: 'vid-portrait-light');
    themeCtl.dark = true;
  });

  testWidgets('cap preview landscape dark', (t) async {
    await shot(t, w: 1280, h: 720, dark: true, name: 'vid-landscape-dark');
  });

  testWidgets('cap preview landscape light', (t) async {
    await shot(t, w: 1280, h: 720, dark: false, name: 'vid-landscape-light');
    themeCtl.dark = true;
  });

  testWidgets('frame takes the clip shape, capped on tall clips', (t) async {
    for (final ar in [0.5625, 1.0, 1.7778]) {
      t.view.physicalSize = const Size(390, 844) * 2;
      t.view.devicePixelRatio = 2;
      await t.pumpWidget(app(Scaffold(body: VideoFrame(aspect: ar, child: const ColoredBox(color: Color(0xFF141024))))));
      await t.pump();
      final size = t.getSize(find.byType(SizedBox).first);
      final inner = t.getSize(find.byType(AspectRatio));
      expect(inner.width / inner.height, closeTo(ar, 0.02));
      if (ar < 1) {
        expect(size.height, lessThanOrEqualTo(844 * 0.65 + 0.5));
      } else {
        expect(size.height, closeTo(size.width / ar, 0.5));
      }
    }
  });
}
