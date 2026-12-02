import 'dart:async';
import 'package:background_downloader/background_downloader.dart';
import 'package:flutter/foundation.dart' show kIsWeb;

/// Real background downloads (Android WorkManager + notification with a progress bar).
/// They keep going when the app is left, and tapping the finished notification opens the file.
class Bg {
  static bool _ready = false;

  static Future<void> init() async {
    if (_ready || kIsWeb) return;
    _ready = true;
    try {
      FileDownloader().configureNotification(
        running: const TaskNotification('بينزّل {displayName}', 'التقدّم {progress}'),
        complete: const TaskNotification('اتنزّل ✓', '{displayName} · اضغط عشان تفتحه'),
        error: const TaskNotification('التنزيل فشل', '{displayName}'),
        paused: const TaskNotification('التنزيل واقف', '{displayName}'),
        progressBar: true,
        tapOpensFile: true,
      );
      // run every download as a foreground service so it survives leaving the app / screen off / Doze
      await FileDownloader().configure(androidConfig: [(Config.runInForeground, Config.always)]);
      await FileDownloader().trackTasks();
      await FileDownloader().resumeFromBackground();
      final st = await FileDownloader().permissions.status(PermissionType.notifications);
      if (st != PermissionStatus.granted) await FileDownloader().permissions.request(PermissionType.notifications);
    } catch (_) {}
  }

  /// run (or re-attach to) a task; true when the file is complete. [onProgress] gets 0..1.
  static Future<bool> run(DownloadTask t, void Function(double) onProgress) async {
    await init();
    final live = await FileDownloader().taskForId(t.taskId);
    if (live != null) {
      // already running in the background: follow it
      final done = Completer<bool>();
      final sub = FileDownloader().updates.listen((u) {
        if (u.task.taskId != t.taskId) return;
        if (u is TaskProgressUpdate && u.progress >= 0) onProgress(u.progress);
        if (u is TaskStatusUpdate && u.status.isFinalState && !done.isCompleted) done.complete(u.status == TaskStatus.complete);
      });
      final ok = await done.future;
      await sub.cancel();
      return ok;
    }
    final r = await FileDownloader().download(t, onProgress: onProgress);
    return r.status == TaskStatus.complete;
  }
}
