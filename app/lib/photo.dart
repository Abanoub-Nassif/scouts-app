import 'dart:convert';
import 'package:file_picker/file_picker.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';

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
  return {'url': url, 'pid': (j['public_id'] ?? '') as String, 'bytes': '$size'};
}

Future<PlatformFile?> pickLibFile(String kind) async {
  final r = await FilePicker.platform.pickFiles(
    type: FileType.custom, withData: false,
    allowedExtensions: kind == 'pdf' ? ['pdf'] : kind == 'audio' ? ['mp3', 'm4a', 'aac', 'ogg', 'opus', 'wav'] : ['mp4', 'mov', 'webm', 'm4v', '3gp'],
  );
  return r == null || r.files.isEmpty ? null : r.files.first;
}
