import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:scouts_app/card_export.dart';
import 'package:scouts_app/data.dart';
void main(){TestWidgetsFlutterBinding.ensureInitialized();test('four up QR PDF has valid document bytes',()async{final m={'n':'عضو تجريبي','r':'member','s':'k','g':'m','bd':'2010-09-19','code':'SC-TEST','tok':'aB3dE5gH7jK9mN2pQ4rS6tUv'};final d=AppData.demo(m,[],[]);final bytes=await qrPdfBytes([m,m,m,m,m],d);expect(String.fromCharCodes(bytes.take(4)),'%PDF');File('${Directory.systemTemp.path}/native-qr-test.pdf').writeAsBytesSync(bytes);});}
