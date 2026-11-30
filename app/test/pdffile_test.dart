import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:scouts_app/pdfcover.dart';

void main() {
  late HttpServer srv;
  final pdf = List<int>.from('%PDF-1.4\n'.codeUnits)..addAll(List.filled(5000, 65));
  var hits = 0;
  setUpAll(() async {
    HttpOverrides.global = null;
    srv = await HttpServer.bind('127.0.0.1', 0);
    srv.listen((r) {
      hits++;
      final p = r.uri.path;
      if (p == '/ok.pdf') { r.response.headers.contentType = ContentType('application', 'pdf'); r.response.add(pdf); }
      else if (p == '/deny.pdf') { r.response.statusCode = 401; r.response.write('{"success":false,"error":{"code":401}}'); }
      else if (p == '/json200.pdf') { r.response.write('{"success":false,"error":{"message":"deny or ACL failure"}}'); }
      else if (p == '/big.pdf') { r.response.add('%PDF-'.codeUnits); r.response.add(List.filled(26 * 1024 * 1024, 1)); }
      r.response.close();
    });
  });
  tearDownAll(() => srv.close(force: true));
  String u(String p) => 'http://127.0.0.1:${srv.port}$p';

  test('a real PDF is streamed to a cache file and reused', () async {
    final f = await pdfFile(u('/ok.pdf'));
    expect(await f.length(), pdf.length);
    final before = hits;
    await pdfFile(u('/ok.pdf'));
    expect(hits, before, reason: 'second open reuses the valid cache file');
  });
  test('401 error page is refused and leaves no file', () async {
    await expectLater(pdfFile(u('/deny.pdf')), throwsA(isA<PdfFetchException>()));
    final left = Directory('${Directory.systemTemp.path}/scouts-pdf').listSync().where((e) => e.path.endsWith('.part')).toList();
    expect(left, isEmpty);
  });
  test('200 response that is JSON, not a PDF, is refused', () async {
    await expectLater(pdfFile(u('/json200.pdf')), throwsA(isA<PdfFetchException>()));
  });
  test('oversize file is refused and cleaned up', () async {
    await expectLater(pdfFile(u('/big.pdf')), throwsA(isA<PdfFetchException>()));
    final left = Directory('${Directory.systemTemp.path}/scouts-pdf').listSync().where((e) => e.path.endsWith('.part')).toList();
    expect(left, isEmpty);
  });
  test('a poisoned cache file is deleted and fetched again', () async {
    final f = await pdfFile(u('/ok.pdf'));
    await f.writeAsString('{"success":false}');
    final g = await pdfFile(u('/ok.pdf'));
    expect(await g.length(), pdf.length);
  });
}
