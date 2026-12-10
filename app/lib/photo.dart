import 'dart:convert';
import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:video_player/video_player.dart';
import 'data.dart';
import 'mp4info.dart';

const cloudName = 'btzuhvgh', uploadPreset = 'scouts_unsigned';

/// Cloudinary unsigned upload, same router as the site
Future<Map<String, String>> uploadImage(XFile f) async {
  final bytes = await f.readAsBytes();
  final req = http.MultipartRequest('POST', Uri.parse('https://api.cloudinary.com/v1_1/$cloudName/image/upload'));
  req.fields['upload_preset'] = uploadPreset;
  req.fields['folder'] = 'scouts';
  req.files.add(http.MultipartFile.fromBytes('file', bytes, filename: f.name.isEmpty ? 'photo.jpg' : f.name));
  final res = await req.send();
  final body = await res.stream.bytesToString();
  final j = jsonDecode(body) as Map<String, dynamic>;
  final url = (j['secure_url'] ?? '') as String;
  if (url.isEmpty) {
    final err = j['error'];
    throw Exception(err is Map ? (err['message'] ?? 'فشل الرفع') : 'فشل الرفع');
  }
  return {'url': url, 'pid': (j['public_id'] ?? '') as String};
}

Future<XFile?> pickPhoto() => ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 2000, maxHeight: 2000, imageQuality: 95);

/// Library files (pdf / audio / video): same unsigned preset, resource type like the site (image | video | raw)
Future<Map<String, String>> uploadPath(String path, String name, String kind, int size) async {
  final type = kind == 'video' || kind == 'audio' ? 'video' : 'raw'; // Cloudinary stores audio under video
  final req = http.MultipartRequest('POST', Uri.parse('https://api.cloudinary.com/v1_1/$cloudName/$type/upload'));
  req.fields['upload_preset'] = uploadPreset;
  req.fields['folder'] = 'scouts';
  req.files.add(await http.MultipartFile.fromPath('file', path, filename: name)); // streamed from disk, never fully in memory
  final res = await req.send();
  final j = jsonDecode(await res.stream.bytesToString()) as Map<String, dynamic>;
  final url = (j['secure_url'] ?? '') as String;
  if (url.isEmpty) {
    final err = j['error'];
    throw Exception(err is Map ? (err['message'] ?? 'فشل الرفع') : 'فشل الرفع');
  }
  final out = {'url': url, 'pid': (j['public_id'] ?? '') as String, 'bytes': '$size'};
  /* a clip carries the same fields the site writes for it, so the app never has to guess */
  if (kind == 'video') out.addAll(await videoFieldsFor(url, path, size));
  return out;
}

/// what the site stores with a clip (cloud.js videoFields): the 720 copy and its shape, the
/// poster frame, and the length. A file whose size cannot be read, or one over the free plan's
/// transformation limit, keeps the upload itself (no720) instead of a copy that would fail.
Future<Map<String, String>> videoFieldsFor(String url, String path, int bytes) async {
  final out = <String, String>{};
  int w = 0, h = 0, ms = 0;
  final c = VideoPlayerController.file(File(path));
  try {
    await c.initialize();
    w = c.value.size.width.round();
    h = c.value.size.height.round();
    ms = c.value.duration.inMilliseconds;
  } catch (_) {}
  /* a controller whose initialize threw also throws on dispose, and the upload has already
     happened: the screen must not say «الرفع فشل» while the file is in Cloudinary */
  try {
    await c.dispose();
  } catch (_) {}
  /* the file's own header is the authority on what is drawn: a phone camera writes the rotation
     into the container and states the size after it in tkhd, while the player's report is the guess
     that once put a portrait clip in a landscape frame. Only when the header says nothing do we
     keep what the player reported. */
  final clip = clipDurations(path);
  if (clip != null) {
    if (clip.videoW > 0 && clip.videoH > 0) {
      w = clip.videoW;
      h = clip.videoH;
    }
    if (ms <= 0) ms = clip.videoMs;
  }
  if (ms > 0) {
    final s = ms ~/ 1000;
    out['dur'] = '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
  }
  final dims = (w > 0 && h > 0) ? v720Dims(w, h) : null;
  if (dims == null || bytes > 40 * 1024 * 1024) {
    out['no720'] = '1';
    /* the shape is still worth keeping: the frame takes it even when the upload itself plays */
    if (w > 0 && h > 0) {
      out['w'] = '$w';
      out['h'] = '$h';
    }
    /* a file over the free plan's limit cannot be transformed at all, so a frame is a request
       Cloudinary refuses every time: it is only asked for when the file is inside the limit */
    if (bytes <= 40 * 1024 * 1024) {
      final p0 = posterFor('', url);
      if (p0.isNotEmpty) out['poster'] = p0;
    }
    return out;
  }
  /* stored in the shape the player will ask for: playUrl cleans a .mov to .mp4 on the way to the
     player, and a copy warmed under one key must not be requested under another */
  final u720 = playableUrl(playableVideoUrl(url, w: w, h: h, box: true));
  if (u720.isEmpty || u720 == url) {
    out['no720'] = '1';
    return out;
  }
  out['url720'] = u720;
  out['w'] = '$w';
  out['h'] = '$h';
  final poster = posterFor('', u720);
  if (poster.isNotEmpty) out['poster'] = poster;
  /* render both now: Cloudinary streams a transformation it has not built yet with no byte
     ranges, and a player that gets that shows 0:00 and drops the sound */
  await warmMedia(u720);
  if (poster.isNotEmpty) await warmMedia(poster);
  return out;
}

/// ask Cloudinary to render the copy now. The first chunk is the proof it exists (the whole
/// asset is derived before the response starts), so the request is closed there: the phone
/// never holds the full copy in memory. cloud.js prewarm() does the same.
Future<void> warmMedia(String u) async {
  final client = http.Client();
  try {
    final res = await client.send(http.Request('GET', Uri.parse(u))).timeout(const Duration(seconds: 4));
    await res.stream.first.timeout(const Duration(seconds: 4));
  } catch (_) {}
  client.close();
}

Future<PlatformFile?> pickLibFile(String kind) async {
  final r = await FilePicker.platform.pickFiles(
    type: FileType.custom, withData: false,
    allowedExtensions: kind == 'pdf' ? ['pdf'] : kind == 'audio' ? ['mp3', 'm4a', 'aac', 'ogg', 'opus', 'wav'] : ['mp4', 'mov', 'webm', 'm4v', '3gp'],
  );
  return r == null || r.files.isEmpty ? null : r.files.first;
}
