import 'package:flutter_test/flutter_test.dart';
import 'package:scouts_app/data.dart';
import 'package:scouts_app/downloads.dart';
import 'package:scouts_app/qr.dart';
import 'package:scouts_app/dash.dart' show siteLink, randToken, randDigits;
import 'package:scouts_app/video_controls.dart' show safeAspect;
import 'package:video_player/video_player.dart' show VideoPlayerValue;
import 'dart:ui' show Size;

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
    const t = ',q_auto:eco,vc_h264:main:4.0,ac_aac,f_mp4';
    expect(playableVideoUrl(orig), 'https://res.cloudinary.com/btzuhvgh/video/upload/w_720$t/v1700000000/scouts/clip.mp4');
    /* both sides a multiple of 16: a decoder that pads to 16 paints the pad green */
    final po = v720Dims(1080, 1920)!;
    expect([po.w, po.h], [720, 1280]);
    final la = v720Dims(1920, 1080)!;
    expect([la.w, la.h], [1280, 720]);
    final sq = v720Dims(1000, 1000)!;
    expect([sq.w, sq.h], [720, 720]);
    expect(v720Dims(0, 0), isNull);
    /* a fresh upload was measured as it is drawn: ask for the whole box */
    expect(playableVideoUrl(orig, w: 720, h: 1280, box: true), 'https://res.cloudinary.com/btzuhvgh/video/upload/c_scale,w_720,h_1280$t/v1700000000/scouts/clip.mp4');
    /* a stored document may carry a size from before its rotation: width only, height from the shape */
    expect(playableVideoUrl(orig, w: 720, h: 1280), 'https://res.cloudinary.com/btzuhvgh/video/upload/c_scale,w_720$t/v1700000000/scouts/clip.mp4');
    /* measured on a real rotated clip: w_720 came back 720x1280 and w_1280,h_720 came back
       1280x720, which is the whole bug: a wrong height turned the picture sideways */
    expect(v720Dims(1920, 1080)!.w, 1280);
    const done = 'https://res.cloudinary.com/btzuhvgh/video/upload/w_720,q_auto:eco/v1/clip.mp4';
    expect(playableVideoUrl(done), done);
    expect(playableVideoUrl('https://example.test/clip.mp4'), 'https://example.test/clip.mp4');
    expect(playableVideoUrl(''), '');
    const img = 'https://res.cloudinary.com/btzuhvgh/image/upload/v1/p.jpg';
    expect(playableVideoUrl(img), img);
  });

  test('a stored clip URL is repaired on its way to the player', () {
    /* the level a phone's decoder refuses is replaced, and the path ends with the container we
       asked Cloudinary for: a browser decodes the old one, a hardware decoder shows black */
    const old = 'https://res.cloudinary.com/btzuhvgh/video/upload/c_scale,w_720,h_1280,q_auto:eco,vc_h264:main:3.1,ac_aac,f_mp4/v1/scouts/a.mov';
    final fixed = playableUrl(old);
    expect(fixed, contains('vc_h264:main:4.0'));
    expect(fixed.endsWith('/v1/scouts/a.mp4'), isTrue);
    /* a poster keeps its own extension */
    const jpg = 'https://res.cloudinary.com/btzuhvgh/video/upload/so_0.5,w_720,q_auto,f_jpg/v1/a.jpg';
    expect(playableUrl(jpg), jpg);
    /* a sound file keeps its own extension: sent through the video branch it would be asked for as
       a.m4a.mp4, which is a public id Cloudinary does not have, and the recording would 404 */
    const m4a = 'https://res.cloudinary.com/btzuhvgh/video/upload/v1/scouts/voice.m4a';
    expect(playableUrl(m4a), m4a);
    /* the guard reads the path, so a query does not slip a recording past it */
    const m4aq = '${m4a}?_a=BAM';
    expect(playableUrl(m4aq), m4aq);
    expect(playableVideoUrl(m4aq), m4aq);
    expect(playableUrl('https://example.test/a.mov'), 'https://example.test/a.mov');
  });

  test('media and library items hand the player the smaller copy', () {
    final m = Media('video', 'https://res.cloudinary.com/btzuhvgh/video/upload/v1/a.mp4');
    expect(m.playUrl, contains('/video/upload/w_720,q_auto:eco,vc_h264:main:4.0,ac_aac,f_mp4/'));
    final l = LibItem(id: 'x', kind: 'video', url: 'https://res.cloudinary.com/btzuhvgh/video/upload/v1/a.mp4');
    expect(l.playUrl, contains('/video/upload/w_720,q_auto:eco,vc_h264:main:4.0,ac_aac,f_mp4/'));
    /* the size stored with the item is the original's: the copy asked for is the 720 box the site
       computes, never a 1080p copy of a 1080p clip */
    final p = LibItem(id: 'p', kind: 'video', url: 'https://res.cloudinary.com/btzuhvgh/video/upload/v1/a.mp4', w: 1080, h: 1920);
    expect(p.playUrl, contains('/video/upload/c_scale,w_720,'));
    expect(p.playUrl.contains('w_1080'), isFalse);
    expect(p.playUrl.endsWith('/v1/a.mp4'), isTrue);
    /* a recording keeps its own extension and gets no video copy */
    final a = LibItem(id: 'a', kind: 'audio', url: 'https://res.cloudinary.com/btzuhvgh/video/upload/v1/scouts/voice.m4a');
    expect(a.playUrl, 'https://res.cloudinary.com/btzuhvgh/video/upload/v1/scouts/voice.m4a');
    expect(a.posterUrl, '');
    expect(m.posterUrl, contains('/video/upload/so_0.5,w_720,q_auto,f_jpg/'));
    /* the copy stored at upload wins over building one, and the poster comes from it */
    const stored = 'https://res.cloudinary.com/btzuhvgh/video/upload/c_scale,w_720,h_1280,q_auto:eco,vc_h264:main:4.0,ac_aac,f_mp4/v1/scouts/a.mp4';
    final s = LibItem(id: 'y', kind: 'video', url: 'https://res.cloudinary.com/btzuhvgh/video/upload/v1/scouts/a.mp4', url720: stored, w: 1080, h: 1920, dur: '0:04');
    expect(s.playUrl, stored);
    /* the whole chain goes: leaving the f_mp4 in it made Cloudinary answer with the video */
    expect(s.posterUrl, 'https://res.cloudinary.com/btzuhvgh/video/upload/so_0.5,w_720,q_auto,f_jpg/v1/scouts/a.jpg');
    expect(s.dur, '0:04');
    /* a clip the plan cannot transform is played as uploaded: no rewriting, no .mp4 */
    const big = 'https://res.cloudinary.com/btzuhvgh/video/upload/v1/scouts/big.mov';
    final n = LibItem(id: 'n', kind: 'video', url: big, w: 1920, h: 1080, no720: true);
    expect(n.playUrl, big);
    final nm = Media('video', big, '', '', '', '', '', 1920, 1080, '', true);
    expect(nm.playUrl, big);
  });

  test('the offline copy is the 720p transcode, and it really is an mp4', () {
    /* the upload was a phone .mov; what the phone keeps is Cloudinary's mp4 copy */
    final l = LibItem(id: 'v1', kind: 'video', url: 'https://res.cloudinary.com/btzuhvgh/video/upload/v1/scouts/a.mov');
    expect(downloads.sourceOf(l), contains('/video/upload/w_720,q_auto:eco,vc_h264:main:4.0,ac_aac,f_mp4/'));
    expect(downloads.extOfUrl(l), 'mp4');
    /* nothing outside the media host reaches the player or the downloader, so a tampered
       document cannot make the phone fetch another host */
    final raw = LibItem(id: 'v2', kind: 'video', url: 'https://example.test/a.webm');
    expect(downloads.sourceOf(raw), '');
    expect(downloads.extOfUrl(raw), 'mp4');
    /* audio is untouched, and a recording keeps its own extension */
    final rec = LibItem(id: 'a1', kind: 'audio', url: 'https://res.cloudinary.com/btzuhvgh/video/upload/v1/scouts/r.m4a');
    expect(downloads.sourceOf(rec), rec.url);
    expect(downloads.extOfUrl(rec), 'm4a');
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
    /* Bebo: the title is the name he typed and only that, so nothing is invented */
    expect(prettyTitle('bf6f8127-7921-49b2-90c4-0022485f3a11', kind: 'فيديو', ts: ts), '');
    expect(prettyTitle('', kind: 'ملف', ts: ts), '');
    expect(prettyLibTitle(LibItem(id: 'x', kind: 'audio', title: 'VID_20261210.mp3', ts: ts)), '');
    /* the file on disk still needs a name */
    expect(fileNameFor(LibItem(id: 'x', kind: 'video', title: 'VID_20261210.mp4', ts: ts)), 'فيديو 10/12');
    expect(prettyLibTitle(LibItem(id: 'x', kind: 'video', title: 'كورال', ts: ts)), 'كورال');
  });

  test('a stream with no size yet never lays the frame out at NaN', () {
    /* what the player answers before the stream reports its size: 0x0, and video_player calls
       that 1.0, which would draw a square box holding a zero-size picture */
    const empty = VideoPlayerValue(duration: Duration.zero, size: Size.zero);
    expect(empty.aspectRatio, 1.0);
    expect(safeAspect(empty), 16 / 9);
    expect(safeAspect(empty, fallback: 9 / 16), 9 / 16);
  });

  test('a poster is an image built from the 720 copy, and only the media host reaches a widget', () {
    const h = 'https://res.cloudinary.com/btzuhvgh/video/upload';
    const t = 'c_scale,w_720,h_1280,q_auto:eco,vc_h264:main:4.0,ac_aac,f_mp4';
    const orig = '$h/v1700000000/scouts/clip.mp4';
    const copy = '$h/$t/v1700000000/scouts/clip.mp4';
    const want = '$h/so_0.5,w_720,q_auto,f_jpg/v1700000000/scouts/clip.jpg';
    /* the old builder left the f_mp4 chain in and Cloudinary answered with the video itself */
    expect(posterFor('$h/so_0.5,w_720,q_auto/$t/v1700000000/scouts/clip.jpg', copy), want);
    expect(posterFor('', copy), want);
    expect(posterFor('', orig), want);
    /* a real image poster is kept */
    expect(posterFor('https://res.cloudinary.com/btzuhvgh/image/upload/v1/p.jpg', copy),
        'https://res.cloudinary.com/btzuhvgh/image/upload/v1/p.jpg');
    /* nothing but https on the media host is handed to the player or an image widget */
    expect(safeMediaUrl(want), want);
    expect(safeMediaUrl('http://res.cloudinary.com/btzuhvgh/video/upload/a.mp4'), '');
    expect(safeMediaUrl('https://evil.test/a.mp4'), '');
    expect(safeMediaUrl('javascript:alert(1)'), '');
    expect(safeMediaUrl(''), '');
    final m = Media('video', 'https://evil.test/a.mp4', '', '', '', '', '', 0, 0, '', false);
    expect(m.playUrl, '');
    expect(m.posterUrl, '');
  });
}
