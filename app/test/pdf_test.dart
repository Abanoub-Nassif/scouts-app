import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:scouts_app/card_export.dart';
import 'package:scouts_app/data.dart';
import 'package:scouts_app/mp4info.dart';
void main(){TestWidgetsFlutterBinding.ensureInitialized();test('four up QR PDF has valid document bytes',()async{final m={'n':'عضو تجريبي','r':'member','s':'k','g':'m','bd':'2010-09-19','code':'SC-TEST','tok':'aB3dE5gH7jK9mN2pQ4rS6tUv'};final d=AppData.demo(m,[],[]);final bytes=await qrPdfBytes([m,m,m,m,m],d);expect(String.fromCharCodes(bytes.take(4)),'%PDF');File('${Directory.systemTemp.path}/native-qr-test.pdf').writeAsBytesSync(bytes);});
/* CI runs this file and age_test.dart only, so the measurement that decides whether the app keeps
   its own camera runs here too. The fixture is 1.000s of picture over 0.400s of sound. */
test('a recorded clip is measured from its own track headers',()async{final d=await clipDurations('test/fixtures/clip_short_audio.mp4');expect(d,isNotNull);expect((d!.videoMs/1000).toStringAsFixed(2),'1.00');expect((d.audioMs/1000).toStringAsFixed(2),'0.42');expect([d.videoW,d.videoH],[96,96]);expect(d.audioShort,isTrue);});}
