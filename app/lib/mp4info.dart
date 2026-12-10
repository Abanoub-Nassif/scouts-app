import 'dart:io';
import 'dart:typed_data';

/// How long each track of a recorded clip really is. The phone's own camera app has handed back
/// clips whose sound stops early (measured once: 3.557s of audio under 7.006s of video) and nothing
/// the player reports says so, so the clip's own track headers are read here.
class ClipDurations {
  const ClipDurations(this.videoMs, this.audioMs,
      {this.videoW = 0, this.videoH = 0, this.rotationDeg = 0});

  final int videoMs;
  final int audioMs;

  /// the size the picture is drawn at: the video track's tkhd size with its matrix applied. The
  /// frame is encoded in sensor orientation and the turn lives in that matrix (measured: the same
  /// frame stays the same size in tkhd after -display_rotation 90, only the matrix changes), so a
  /// size read from tkhd alone would put a portrait clip in a landscape frame.
  final int videoW;
  final int videoH;

  /// 0, 90, 180 or 270: how far the picture is turned from the frame that is encoded
  final int rotationDeg;

  bool get hasAudio => audioMs > 0;

  /// the sound stops well before the picture: more than a third of a second short, or missing
  bool get audioShort => videoMs > 0 && (!hasAudio || audioMs + 350 < videoMs);
}

/// Reads the moov box of an mp4/m4a. Null when the bytes are not an mp4 or state no length at all.
ClipDurations? parseMp4Durations(Uint8List b) {
  final moov = _find(b, 0, b.length, 'moov');
  if (moov == null) return null;
  var v = 0, a = 0, vw = 0, vh = 0, vrot = 0;
  for (final t in _all(b, moov.$2, moov.$3, 'trak')) {
    final mdia = _find(b, t.$2, t.$3, 'mdia');
    if (mdia == null) continue;
    final hdlr = _find(b, mdia.$2, mdia.$3, 'hdlr');
    final mdhd = _find(b, mdia.$2, mdia.$3, 'mdhd');
    if (hdlr == null || mdhd == null || hdlr.$2 + 12 > hdlr.$3) continue;
    final kind = String.fromCharCodes(b.sublist(hdlr.$2 + 8, hdlr.$2 + 12));
    final ms = _mdhd(b, mdhd.$2, mdhd.$3);
    if (kind == 'vide' && v == 0) {
      v = ms;
      final tkhd = _find(b, t.$2, t.$3, 'tkhd');
      if (tkhd != null) {
        final s = _tkhdInfo(b, tkhd.$2, tkhd.$3);
        vw = s.$1;
        vh = s.$2;
        vrot = s.$3;
      }
    }
    if (kind == 'soun' && a == 0) a = ms;
  }
  if (v == 0 && a == 0) return null;
  return ClipDurations(v, a, videoW: vw, videoH: vh, rotationDeg: vrot);
}

/// The same for a file on disk. Only the moov box is read, never the whole clip, so a 40 MB
/// recording costs a few kilobytes of memory. It is synchronous on purpose: the box a preview is
/// drawn in is decided from it, and a shape that arrives a frame late was drawn wrong first.
ClipDurations? clipDurations(String path) {
  RandomAccessFile? f;
  try {
    f = File(path).openSync();
    final len = f.lengthSync();
    var p = 0;
    while (p + 8 <= len) {
      f.setPositionSync(p);
      final head = f.readSync(16);
      if (head.length < 8) break;
      var size = _u32(head, 0);
      final type = String.fromCharCodes(head.sublist(4, 8));
      var h = 8;
      if (size == 1) {
        if (head.length < 16) break;
        size = _u64(head, 8);
        h = 16;
      } else if (size == 0) {
        size = len - p;
      }
      if (size < h) break;
      if (type == 'moov') {
        const cap = 8 << 20;
        f.setPositionSync(p);
        return parseMp4Durations(f.readSync(size > cap ? cap : size));
      }
      p += size;
    }
  } catch (_) {
    /* a file that is not an mp4, or one that vanished: the caller shows no measurement */
  } finally {
    try {
      f?.closeSync();
    } catch (_) {}
  }
  return null;
}

int _u32(Uint8List b, int p) => (b[p] << 24) | (b[p + 1] << 16) | (b[p + 2] << 8) | b[p + 3];

int _u64(Uint8List b, int p) => (_u32(b, p) << 32) | _u32(b, p + 4);

Iterable<(String, int, int)> _boxes(Uint8List b, int start, int end) sync* {
  var p = start;
  while (p + 8 <= end) {
    var size = _u32(b, p);
    final type = String.fromCharCodes(b.sublist(p + 4, p + 8));
    var head = 8;
    if (size == 1) {
      if (p + 16 > end) return;
      size = _u64(b, p + 8);
      head = 16;
    } else if (size == 0) {
      size = end - p;
    }
    if (size < head || p + size > end) return;
    yield (type, p + head, p + size);
    p += size;
  }
}

(String, int, int)? _find(Uint8List b, int start, int end, String type) {
  for (final x in _boxes(b, start, end)) {
    if (x.$1 == type) return x;
  }
  return null;
}

List<(String, int, int)> _all(Uint8List b, int start, int end, String type) =>
    _boxes(b, start, end).where((x) => x.$1 == type).toList();

/// tkhd gives the size of the frame as it is encoded plus a 3x3 matrix (16.16 fixed point) that
/// says how it is turned for display: width/height at 76/80 (v0) or 88/92 (v1), the matrix at 40
/// (v0) or 52 (v1). The matrix's second word is the sine term, and it is zero unless the picture is
/// turned a quarter; a quarter turn swaps the pair, a half turn keeps it.
(int, int, int) _tkhdInfo(Uint8List b, int start, int end) {
  if (start >= end) return (0, 0, 0);
  final v1 = b[start] == 1;
  final at = start + (v1 ? 88 : 76);
  if (at + 8 > end) return (0, 0, 0);
  var w = _u32(b, at) >> 16, h = _u32(b, at + 4) >> 16;
  final m = start + (v1 ? 52 : 40);
  if (m + 36 > end) return (w, h, 0);
  const neg = 0x80000000;
  final sin = _u32(b, m + 4);
  if (sin != 0) {
    final t = w;
    w = h;
    h = t;
    /* the sine is negative for a quarter turn one way and positive for the other */
    return (w, h, (sin & neg) != 0 ? 90 : 270);
  }
  final cos = _u32(b, m + 16);
  if ((_u32(b, m) & neg) != 0 && (cos & neg) != 0) return (w, h, 180);
  return (w, h, 0);
}

/// mdhd: version+flags, created, modified, timescale, duration — 4-byte fields on v0, 8-byte on v1
int _mdhd(Uint8List b, int start, int end) {
  if (start >= end) return 0;
  final int ts, dur;
  if (b[start] == 1) {
    if (start + 32 > end) return 0;
    ts = _u32(b, start + 20);
    dur = _u64(b, start + 24);
  } else {
    if (start + 20 > end) return 0;
    ts = _u32(b, start + 12);
    dur = _u32(b, start + 16);
  }
  if (ts <= 0 || dur <= 0 || dur == 0xFFFFFFFF) return 0;
  return (dur * 1000 / ts).round();
}
