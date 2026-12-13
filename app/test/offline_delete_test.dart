import 'dart:io';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:scouts_app/data.dart';
import 'package:scouts_app/downloads.dart';

/// isolated fixtures only: a temp folder stands in for the app folder, a fake channel for MediaStore
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tmp;
  final calls = <MethodCall>[];
  String Function(MethodCall) native = (_) => 'none';

  setUp(() async {
    tmp = Directory.systemTemp.createTempSync('scouts_dl');
    calls.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(const MethodChannel('plugins.flutter.io/path_provider'), (c) async => tmp.path);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(const MethodChannel('com.marmina.scouts/files'), (c) async { calls.add(c); return native(c); });
  });

  Future<(Downloads, LibItem, File)> fixture() async {
    final d = Downloads();
    final dir = Directory('${tmp.path}/downloads')..createSync(recursive: true);
    final f = File('${dir.path}/v1.mp4')..writeAsBytesSync(List.filled(1000, 1));
    await d.init();
    return (d, LibItem(id: 'v1', title: 'درس', kind: 'video', url: 'https://res.cloudinary.com/x/video/upload/a.mp4'), f);
  }

  /// a record as the phone now reports it: shown path | ref | name | notification id | sha | modification time
  String saved(String ref, {String name = 'x.mp4', String sha = 'abc', int mt = 0, int nid = 7}) =>
      'saved|Download/Scouts/$name|$ref|$name|$nid|$sha|$mt';

  String pre10(String path, {String name = 'x.mp4', String sha = 'abc', int mt = 1700000000000}) =>
      saved(path, name: name, sha: sha, mt: mt, nid: -1);

  test('export records the uri, the hash and the size; delete removes both copies and the record', () async {
    final (d, l, f) = await fixture();
    native = (c) => c.method == 'saveDownload' ? saved('content://media/external/downloads/42') : 'removed';
    expect(await d.export(l), 'Download/Scouts/x.mp4');
    final r = await d.deleteOffline(l);
    expect(r.app, true); expect(r.removed, 1); expect(r.absent, 0); expect(r.left, 0); expect(r.unchecked, 0); expect(r.busy, false);
    expect(f.existsSync(), false); expect(d.has('v1'), false);
    final del = calls.firstWhere((c) => c.method == 'deleteDownload');
    expect(del.arguments['ref'], 'content://media/external/downloads/42');
    expect(del.arguments['size'], 1000);
    expect(del.arguments['sha'], 'abc');
    expect(File('${tmp.path}/scouts_exports.json').readAsStringSync().contains('42'), false);
  });

  test('the phone refuses: the app copy still goes, and the record stays for a retry', () async {
    final (d, l, f) = await fixture();
    native = (c) => c.method == 'saveDownload' ? saved('content://media/external/downloads/42') : 'denied';
    await d.export(l);
    final r = await d.deleteOffline(l);
    expect(r.app, true); expect(r.removed, 0); expect(r.unchecked, 1);
    expect(f.existsSync(), false); expect(d.has('v1'), false);
    expect(d.hasTrackedExport('v1'), true); // the next delete of this clip retries it
  });

  test('an unreadable provider or an invisible row is never called a deleted file', () async {
    final (d, l, f) = await fixture();
    native = (c) => c.method == 'saveDownload' ? saved('content://media/external/downloads/42') : 'unknown';
    await d.export(l);
    final r = await d.deleteOffline(l);
    expect(r.app, true); expect(r.removed, 0); expect(r.absent, 0); expect(r.unchecked, 1);
    expect(d.hasTrackedExport('v1'), true);
  });

  test('a copy that is no longer ours is left alone and forgotten, never retried forever', () async {
    final (d, l, f) = await fixture();
    native = (c) => c.method == 'saveDownload' ? saved('content://media/external/downloads/42') : 'mismatch';
    await d.export(l);
    final r = await d.deleteOffline(l);
    expect(r.app, true); expect(r.left, 1); expect(r.removed, 0); expect(r.unchecked, 0);
    expect(f.existsSync(), false);
    expect(d.hasTrackedExport('v1'), false);
  });

  test('a download with no record: nothing in Download/Scouts is asked for or guessed', () async {
    final (d, l, f) = await fixture();
    native = (c) => 'removed';
    final r = await d.deleteOffline(l);
    expect(r.app, true); expect(r.removed + r.absent + r.left + r.unchecked + r.manual, 0);
    expect(calls.where((c) => c.method == 'deleteDownload'), isEmpty);
    expect(f.existsSync(), false);
  });

  test('two exports, one refused: the removed one is settled, the refused one is kept', () async {
    final (d, l, f) = await fixture();
    var n = 0;
    native = (c) {
      if (c.method == 'saveDownload') { n++; return saved('content://media/external/downloads/4$n', nid: n); }
      return c.arguments['ref'].toString().endsWith('41') ? 'removed' : 'denied';
    };
    await d.export(l); await d.export(l);
    final r = await d.deleteOffline(l);
    expect(r.app, true); expect(r.removed, 1); expect(r.unchecked, 1);
    final raw = File('${tmp.path}/scouts_exports.json').readAsStringSync();
    expect(raw.contains('42'), true); expect(raw.contains('41'), false);
  });

  test('record cannot be saved: the fresh copy is taken back out', () async {
    final (d, l, f) = await fixture();
    native = (c) => c.method == 'saveDownload' ? saved('content://media/external/downloads/9') : 'removed';
    Directory('${tmp.path}/scouts_exports.json.0.tmp').createSync(); // makes the write fail
    expect(await d.export(l), isNull);
    expect(calls.where((c) => c.method == 'deleteDownload').length, 1);
  });

  test('only video exports are tracked; an audio export behaves as before', () async {
    final (d, l, f) = await fixture();
    native = (c) => 'saved|Download/Scouts/x.m4a|content://media/external/downloads/5|x.m4a|2|abc|0';
    final a = LibItem(id: 'a1', title: 'صوت', kind: 'audio', url: 'https://res.cloudinary.com/x/video/upload/a.m4a');
    File('${tmp.path}/downloads/a1.mp3').writeAsBytesSync([1, 2, 3]);
    await d.init();
    expect(await d.export(a), 'Download/Scouts/x.m4a');
    expect(d.hasTrackedExport('a1'), false);
    expect(File('${tmp.path}/scouts_exports.json').existsSync(), false);
  });

  test('no hash from the phone: the copy is not recorded and is taken back out', () async {
    final (d, l, f) = await fixture();
    native = (c) => c.method == 'saveDownload' ? saved('content://media/external/downloads/42', sha: '') : 'removed';
    expect(await d.export(l), isNull);
    expect(d.hasTrackedExport('v1'), false);
    expect(calls.where((c) => c.method == 'deleteDownload').length, 1);
  });

  test('a pre-10 copy is never deleted by the app: it is left alone and said so', () async {
    final (d, l, f) = await fixture();
    native = (c) => c.method == 'saveDownload' ? pre10('/storage/emulated/0/Download/Scouts/x.mp4') : 'manual';
    await d.export(l);
    final r = await d.deleteOffline(l);
    expect(r.app, true); expect(r.manual, 1); expect(r.removed, 0); expect(r.unchecked, 0);
    expect(f.existsSync(), false); // the app's own copy still goes
    expect(d.hasTrackedExport('v1'), false); // nothing to retry: the app will not delete that file
  });

  test('a pre-10 copy the app cannot even find is reported as not found, not as deleted', () async {
    final (d, l, f) = await fixture();
    native = (c) => c.method == 'saveDownload' ? pre10('/storage/emulated/0/Download/Scouts/x.mp4') : 'absent';
    await d.export(l);
    final r = await d.deleteOffline(l);
    expect(r.app, true); expect(r.absent, 1); expect(r.removed, 0);
    expect(d.hasTrackedExport('v1'), false);
  });

  test('rollback refused: the copy stays tracked so a later delete can still find it', () async {
    final (d, l, f) = await fixture();
    native = (c) => c.method == 'saveDownload' ? saved('content://media/external/downloads/42', sha: '') : 'denied';
    expect(await d.export(l), isNull);
    expect(d.hasTrackedExport('v1'), true);
  });

  test('two exports of one clip are both recorded, one after the other', () async {
    final (d, l, f) = await fixture();
    var n = 0;
    native = (c) => c.method == 'saveDownload' ? saved('content://media/external/downloads/4${++n}', nid: n) : 'removed';
    await Future.wait([d.export(l), d.export(l)]);
    final raw = File('${tmp.path}/scouts_exports.json').readAsStringSync();
    expect('"ref"'.allMatches(raw).length, 2);
    final r = await d.deleteOffline(l);
    expect(r.app, true); expect(r.removed, 2);
    expect(calls.where((c) => c.method == 'deleteDownload').length, 2);
  });

  test('exact private-file boundary: a sibling id, another extension and a temp file are never touched', () async {
    final (d, l, f) = await fixture();
    final dir = Directory('${tmp.path}/downloads');
    final sibling = File('${dir.path}/v1.b.mp4')..writeAsBytesSync([9]);      // another item whose id starts the same way
    final other = File('${dir.path}/v1x.mp4')..writeAsBytesSync([9]);         // a longer id
    final part = File('${dir.path}/v1.mp4.part')..writeAsBytesSync([9]);      // a download still running
    final second = File('${dir.path}/v1.m4v')..writeAsBytesSync([8]);         // our own copy, older extension
    native = (c) => 'removed';
    final r = await d.deleteOffline(l);
    expect(r.app, true);
    expect(f.existsSync(), false);
    expect(second.existsSync(), false);
    expect(sibling.existsSync(), true);
    expect(other.existsSync(), true);
    expect(part.existsSync(), true);
  });

  test('delete is refused while an export for the clip is in progress', () async {
    final (d, l, f) = await fixture();
    native = (c) => 'removed';
    d.beginExport('v1');
    final r = await d.deleteOffline(l);
    expect(r.busy, true); expect(r.app, false);
    expect(f.existsSync(), true);
    expect(calls.where((c) => c.method == 'deleteDownload'), isEmpty);
    d.endExport('v1');
    expect((await d.deleteOffline(l)).app, true);
  });

  test('the API level is asked once, and an unreadable answer counts as legacy', () async {
    final (d, l, f) = await fixture();
    var asked = 0;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(const MethodChannel('com.marmina.scouts/files'), (c) async {
      if (c.method == 'sdkInt') { asked++; return 33; }
      return 'none';
    });
    expect(await d.androidSdk(), 33);
    expect(await d.androidSdk(), 33);
    expect(asked, 1);
    final d2 = Downloads();
    await d2.init();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(const MethodChannel('com.marmina.scouts/files'), (c) async => 'none');
    expect(await d2.androidSdk(), 0); // unreadable: legacy, never the benefit of the doubt
  });
}
