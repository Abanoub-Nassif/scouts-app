import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:scouts_app/mp4info.dart';

/// fixtures/clip_short_audio.mp4: 1.000s of picture over 0.400s of sound, made with ffmpeg — the
/// shape the phone's camera app handed back once (7.006s of picture, 3.557s of sound)
Uint8List _clip() => File('test/fixtures/clip_short_audio.mp4').readAsBytesSync();

void main() {
  test('a clip whose sound stops early is measured from its own track headers', () {
    final d = parseMp4Durations(_clip());
    expect(d, isNotNull);
    expect((d!.videoMs / 1000).toStringAsFixed(2), '1.00');
    /* 0.40s of sound is 0.42 in the track header: AAC pads to whole 1024-sample frames */
    expect((d.audioMs / 1000).toStringAsFixed(2), '0.42');
    expect(d.hasAudio, isTrue);
    expect(d.audioShort, isTrue);
    /* the video track's own header states the size the picture is drawn at */
    expect([d.videoW, d.videoH], [96, 96]);
  });

  test('the same file read from disk through the moov box', () {
    final d = clipDurations('test/fixtures/clip_short_audio.mp4');
    expect(d, isNotNull);
    expect((d!.videoMs / 1000).toStringAsFixed(2), '1.00');
    expect((d.audioMs / 1000).toStringAsFixed(2), '0.42');
  });

  test('a clip whose frame is turned a quarter reports the size it is drawn at', () {
    /* fixtures/clip_rotated.mp4: 160x96 of picture with a 90 degree display matrix, so it is drawn
       96x160. The tkhd size alone would call it landscape. */
    final d = clipDurations('test/fixtures/clip_rotated.mp4');
    expect(d, isNotNull);
    expect([d!.videoW, d.videoH], [96, 160]);
    expect(d.rotationDeg, 90);
  });

  test('bytes that are not an mp4 report nothing instead of guessing', () {
    expect(parseMp4Durations(Uint8List.fromList([1, 2, 3, 4, 5, 6, 7, 8, 9])), isNull);
    expect(parseMp4Durations(Uint8List(0)), isNull);
  });

  test('a short sound is a real gap, not a rounding difference', () {
    expect(const ClipDurations(7000, 6900).audioShort, isFalse);
    expect(const ClipDurations(7000, 6000).audioShort, isTrue);
    expect(const ClipDurations(7000, 0).audioShort, isTrue);
    expect(const ClipDurations(7000, 0).hasAudio, isFalse);
    expect(const ClipDurations(7000, 3557).audioShort, isTrue);
  });
}
