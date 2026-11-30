import 'dart:convert';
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

Future<XFile?> pickPhoto() => ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 900, maxHeight: 900, imageQuality: 82);
