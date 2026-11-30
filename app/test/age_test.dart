import 'package:flutter_test/flutter_test.dart';
import 'package:scouts_app/age.dart';
void main() {
 test('calendar birthday and strict ISO order', () {
 final n=DateTime(2026,11,30);
 expect(ageFromBirth('2010-12-01',n),15);
 expect(ageFromBirth('2010-11-30',n),16);
 expect(ageFromBirth('2010-03-12',DateTime(2026,3,11)),15);
 expect(ageFromBirth('2010-03-12',DateTime(2026,3,12)),16);
 expect(ageFromBirth('12/03/2010',n),null);
 expect(ageFromBirth('2010-02-30',n),null);
 });
}
