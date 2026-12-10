import 'dart:io';

/// Removes a temporary capture (the app's camera clip, a mic recording, a picker's copy) once the
/// uploaded copy is stored. Without it the cache grows with every clip a member records.
void dropTemp(String path) {
  if (path.isEmpty) return;
  try {
    final f = File(path);
    if (f.existsSync()) f.deleteSync();
  } catch (_) {
    /* a file that is gone, or one the OS will clear itself: nothing to report to the member */
  }
}
