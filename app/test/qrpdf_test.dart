import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:scouts_app/card_export.dart';
import 'package:scouts_app/data.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('qr pdf bytes', () async {
    final d = AppData();
    final ms = List.generate(9, (i) => <String, dynamic>{'n': 'مارمينا نصيف $i', 's': 'k', 'g': 'm', 'r': 'member', 'code': 'SC-10$i', 'tok': 'tok$i', 'bd': '2012-01-01'});
    final sw = Stopwatch()..start();
    final b = await qrPdfBytes(ms, d);
    File('/tmp/qr-test.pdf').writeAsBytesSync(b);
    print('PDFBYTES ${b.length} in ${sw.elapsedMilliseconds}ms');
  });
}
