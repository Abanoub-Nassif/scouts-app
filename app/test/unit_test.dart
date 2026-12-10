import 'package:flutter_test/flutter_test.dart';
import 'package:scouts_app/data.dart';
import 'package:scouts_app/qr.dart';
import 'package:scouts_app/dash.dart' show siteLink, randToken, randDigits;

void main() {
  test('card token from a card URL and from a bare token', () {
    expect(cardToken('https://abanoub-nassif.github.io/scouts-app/#q=AbCdEfGhJkMnPqRsTuVwXy23'), 'AbCdEfGhJkMnPqRsTuVwXy23');
    expect(cardToken('SCOUTS1.whatever&q=AbCdEfGhJkMnPqRsTuVwXy23'), 'AbCdEfGhJkMnPqRsTuVwXy23');
    expect(cardToken('AbCdEfGhJkMnPqRsTuVwXy23'), 'AbCdEfGhJkMnPqRsTuVwXy23');
    expect(cardToken('hello world'), isNull);
    expect(cardToken('short1234'), isNull);
    expect(cardToken(''), isNull);
    expect(cardToken(null), isNull);
  });

  test('the card link round-trips back to its token', () {
    final tok = randToken();
    expect(tok.length, 24);
    expect(cardToken(siteLink(tok)), tok);
  });

  test('a generated password is eight digits', () {
    final p = randDigits(8);
    expect(p.length, 8);
    expect(RegExp(r'^[0-9]{8}$').hasMatch(p), isTrue);
  });

  test('time ago never throws and reads in Arabic', () {
    final now = DateTime.now().millisecondsSinceEpoch;
    expect(ago(0), 'دلوقتي');
    expect(ago(now - 5000), 'دلوقتي');
    expect(ago(now - 120000), 'منذ 2 دقيقة');
    expect(ago(now - 7200000), 'منذ 2 ساعة');
    expect(ago(now - 90000000), 'أمس');
    expect(ago(now - 300000000), 'منذ 3 يوم');
    expect(ago(now - 900000000), 'منذ 10 يوم');
    expect(ago(now - 5000000000), 'منذ 1 شهر');
    expect(ago(now + 500000), 'دلوقتي'); // future timestamp is clamped, not thrown
  });

  test('stage labels follow the member gender', () {
    final d = AppData();
    d.me = {'s': 'k', 'g': 'f'};
    expect(d.stageLabel('k'), 'مرشدات');
    d.me = {'s': 'k', 'g': 'm'};
    expect(d.stageLabel('k'), 'كشافة');
    expect(d.stageLabel('all'), 'كل المراحل');
  });

  test('a card token reads at 24 and at 26 characters, nothing else', () {
    expect(cardToken('#q=AbCdEfGhJkMnPqRsTuVwXy23'), 'AbCdEfGhJkMnPqRsTuVwXy23');
    expect(cardToken('#q=AbCdEfGhJkMnPqRsTuVwXy2345'), 'AbCdEfGhJkMnPqRsTuVwXy2345');
    expect(cardToken('AbCdEfGhJkMnPqRsTuVwXy2345'), 'AbCdEfGhJkMnPqRsTuVwXy2345');
    expect(cardToken('AbCdEfGhJkMnPqRsTuVwXy234'), isNull);
    expect(cardToken('AbCdEfGhJkMnPqRsTuVwXy23456'), isNull);
  });

  test('an admin card logs in with its token, the owner card is identity only', () {
    final tok = randToken();
    /* an admin's card is a login card, exactly like a member's */
    expect(cardQrData({'n': 'كيرلس', 'r': 'stage', 'tok': tok}), endsWith('#q=$tok'));
    expect(cardToken(cardQrData({'n': 'كيرلس', 'r': 'super', 'tok': tok})), tok);
    /* an admin with no card yet shows who they are, not a credential */
    final id = cardQrData({'n': 'مريم جرجس', 'code': 'SC-1042', 'r': 'stage'});
    expect(id.startsWith('SCOUTS1.'), isTrue);
    final back = decodeIdentityCard(id)!;
    expect(back['n'], 'مريم جرجس');
    expect(back['c'], 'SC-1042');
    expect(back['r'], 'stage');
    /* an identity card is not a card token: the scanner can never sign in with it */
    expect(cardToken(id), isNull);
    /* the owner's card never carries a credential, even when the document has a token */
    final own = cardQrData({'n': 'أبانوب نصيف', 'code': 'SC-1001', 'r': 'owner', 'tok': tok});
    expect(own.startsWith('SCOUTS1.'), isTrue);
    expect(cardToken(own), isNull);
    expect(decodeIdentityCard(own)!['r'], 'owner');
    /* a plain member with no card has no QR at all */
    expect(cardQrData({'n': 'بيشوي', 'r': 'member'}), '');
  });

  test('a video is played from a 720p copy, not the original upload', () {
    const orig = 'https://res.cloudinary.com/btzuhvgh/video/upload/v1700000000/scouts/clip.mp4';
    expect(playableVideoUrl(orig), 'https://res.cloudinary.com/btzuhvgh/video/upload/w_720,q_auto:eco,f_mp4,vc_h264/v1700000000/scouts/clip.mp4');
    const done = 'https://res.cloudinary.com/btzuhvgh/video/upload/w_720,q_auto:eco/v1/clip.mp4';
    expect(playableVideoUrl(done), done);
    expect(playableVideoUrl('https://example.test/clip.mp4'), 'https://example.test/clip.mp4');
    expect(playableVideoUrl(''), '');
    const img = 'https://res.cloudinary.com/btzuhvgh/image/upload/v1/p.jpg';
    expect(playableVideoUrl(img), img);
  });

  test('media and library items hand the player the smaller copy', () {
    final m = Media('video', 'https://res.cloudinary.com/btzuhvgh/video/upload/v1/a.mp4');
    expect(m.playUrl, contains('/video/upload/w_720,q_auto:eco,f_mp4,vc_h264/'));
    final l = LibItem(id: 'x', kind: 'video', url: 'https://res.cloudinary.com/btzuhvgh/video/upload/v1/a.mp4');
    expect(l.playUrl, contains('/video/upload/w_720,q_auto:eco,f_mp4,vc_h264/'));
    expect(m.posterUrl, contains('/video/upload/so_0.5,w_720/'));
  });

  test('a phone file name never shows as a title', () {
    /* the raw value the library doc carried, and the shapes a phone produces */
    expect(looksLikeFileId('bf6f8127-7921-49b2-90c4-0022485f3a11'), isTrue);
    expect(looksLikeFileId('VID_20261210_213045.mp4'), isTrue);
    expect(looksLikeFileId('IMG-20261210-WA0003.jpg'), isTrue);
    expect(looksLikeFileId('a1b2c3d4e5f60718293a4b5c6d7e8f90'), isTrue);
    /* a title a human wrote is left alone, spaces and all */
    expect(looksLikeFileId('اجتماع الفريق'), isFalse);
    expect(looksLikeFileId('ترانيم العيد'), isFalse);
    expect(looksLikeFileId('القداس 10/12'), isFalse);
    expect(prettyTitle('ترانيم العيد', kind: 'فيديو'), 'ترانيم العيد');
    /* the UUID becomes a readable label with the item's date, the stored value is untouched */
    final ts = DateTime(2026, 12, 10, 21, 30).millisecondsSinceEpoch;
    expect(prettyTitle('bf6f8127-7921-49b2-90c4-0022485f3a11', kind: 'فيديو', ts: ts), 'فيديو 10/12');
    expect(prettyTitle('', kind: 'ملف', ts: ts), 'ملف 10/12');
    expect(prettyLibTitle(LibItem(id: 'x', kind: 'audio', title: 'VID_20261210.mp3', ts: ts)), 'تسجيل 10/12');
    expect(prettyLibTitle(LibItem(id: 'x', kind: 'video', title: 'كورال', ts: ts)), 'كورال');
  });
}
