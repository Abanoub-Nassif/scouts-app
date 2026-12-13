package com.marmina.scouts

import android.content.ContentValues
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.provider.MediaStore
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity: FlutterActivity() {
    private var pendingBytes: ByteArray? = null
    private var pendingResult: MethodChannel.Result? = null
    override fun configureFlutterEngine(engine: FlutterEngine) {
        super.configureFlutterEngine(engine)
        MethodChannel(engine.dartExecutor.binaryMessenger, "com.marmina.scouts/files").setMethodCallHandler { call, result ->
            if (call.method == "sdkInt") { result.success(Build.VERSION.SDK_INT); return@setMethodCallHandler }
            if (call.method == "canInstall") { result.success(if (Build.VERSION.SDK_INT >= 26) packageManager.canRequestPackageInstalls() else true); return@setMethodCallHandler }
            if (call.method == "openInstallSettings") {
                try { startActivity(Intent(android.provider.Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES, Uri.parse("package:$packageName"))); result.success("opened") } catch (e: Exception) { result.error("failed", e.message, null) }
                return@setMethodCallHandler
            }
            if (call.method == "installApk") {
                try {
                    val f = File(call.argument<String>("path") ?: "")
                    if (!f.exists()) { result.error("missing", "apk missing", null); return@setMethodCallHandler }
                    val u = FileProvider.getUriForFile(this, "$packageName.cards", f)
                    val i = Intent(Intent.ACTION_VIEW).apply { setDataAndType(u, "application/vnd.android.package-archive"); addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_ACTIVITY_NEW_TASK) }
                    startActivity(i); result.success("opened")
                } catch (e: Exception) { result.error("failed", e.message, null) }
                return@setMethodCallHandler
            }
            if (call.method == "openPdf" || call.method == "sharePdf") {
                try {
                    val u = Uri.parse(call.argument<String>("uri") ?: "")
                    if (call.method == "openPdf") {
                        startActivity(Intent.createChooser(Intent(Intent.ACTION_VIEW).apply { setDataAndType(u, "application/pdf"); addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION) }, "افتح الملف"))
                    } else {
                        startActivity(Intent.createChooser(Intent(Intent.ACTION_SEND).apply { type = "application/pdf"; putExtra(Intent.EXTRA_STREAM, u); addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION); clipData = android.content.ClipData.newRawUri("pdf", u) }, "شارك أو اطبع"))
                    }
                    result.success("opened")
                } catch (e: Exception) { result.error("failed", e.message, null) }
                return@setMethodCallHandler
            }
            if (call.method == "deleteDownload") {
                /* removes only a copy this app exported into Download/Scouts and recorded: ref is the MediaStore uri
                   (Android 10+) or the file path (before 10). No ref means nothing was recorded, and nothing is guessed
                   or deleted. Answers, and never turns "could not check" into "already gone":
                   removed | absent | mismatch | denied | unknown | manual */
                val ref = call.argument<String>("ref") ?: ""
                val name = call.argument<String>("name") ?: ""
                val size = (call.argument<Number>("size") ?: 0).toLong()
                val sha = call.argument<String>("sha") ?: ""
                val mt = (call.argument<Number>("mt") ?: 0).toLong()
                try {
                    if (ref.isEmpty()) { result.success("none"); return@setMethodCallHandler }
                    /* a provider query and the SHA-256 of a whole video are not main-thread work: the UI would
                       freeze for as long as the file is big */
                    Thread {
                        var r = "unknown"
                        try { r = deleteRecorded(ref, name, size, sha, mt) } catch (e: Exception) { r = "unknown" }
                        runOnUiThread {
                            if (r == "removed" || r == "absent") cancelSaved(ref)
                            result.success(r)
                        }
                    }.start()
                } catch (e: Exception) { result.success("unknown") }
                return@setMethodCallHandler
            }
            if (call.method == "saveDownload") {
                /* the library copy lives in the app's private folder: this puts a second copy where
                   the user can see it (Download/Scouts), through MediaStore on Android 10+ */
                val path = call.argument<String>("path") ?: ""
                val raw = call.argument<String>("name") ?: "file"
                val name = raw.replace(Regex("[\\\\/:*?\"<>|]"), "_")
                val mime = call.argument<String>("mime") ?: "application/octet-stream"
                val f = File(path)
                if (!f.exists()) { result.error("missing", "file missing", null); return@setMethodCallHandler }
                /* a 70-100 MB copy must never run on the main thread: the UI would freeze */
                Thread {
                    var saved: String? = null
                    var failure: String? = null
                    try {
                        if (Build.VERSION.SDK_INT >= 29) {
                            val values = ContentValues().apply {
                                put(MediaStore.MediaColumns.DISPLAY_NAME, name)
                                put(MediaStore.MediaColumns.MIME_TYPE, mime)
                                put(MediaStore.MediaColumns.RELATIVE_PATH, "Download/Scouts")
                                put(MediaStore.MediaColumns.IS_PENDING, 1)
                            }
                            val uri = contentResolver.insert(MediaStore.Downloads.EXTERNAL_CONTENT_URI, values) ?: throw Exception("insert failed")
                            try {
                                contentResolver.openOutputStream(uri)?.use { out -> f.inputStream().use { it.copyTo(out) } } ?: throw Exception("write failed")
                                values.clear(); values.put(MediaStore.MediaColumns.IS_PENDING, 0); contentResolver.update(uri, values, null, null)
                                /* Android renames a clash («x (1).mp4»): the name it really got is what a delete must match */
                                var shown = name
                                contentResolver.query(uri, arrayOf(MediaStore.MediaColumns.DISPLAY_NAME), null, null, null)?.use { c -> if (c.moveToFirst()) shown = c.getString(0) ?: name }
                                /* the hash of the copy just written is the only thing a later delete can check the bytes
                                   against: without it the copy is rolled back rather than left untracked */
                                val sha = sha256Of(uri)
                                val nid = notifyDone(uri, mime, shown, true)
                                saved = "saved|Download/Scouts/" + shown + "|" + uri.toString() + "|" + shown + "|" + nid + "|" + sha + "|0"
                            } catch (e: Exception) { contentResolver.delete(uri, null, null); throw e }
                        } else {
                            val dir = File(Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_DOWNLOADS), "Scouts"); dir.mkdirs()
                            /* never overwrite a file that is already there, whoever put it there: a clash gets «name (n).ext» */
                            val dot = name.lastIndexOf('.')
                            val stem = if (dot > 0) name.substring(0, dot) else name
                            val ext = if (dot > 0) name.substring(dot) else ""
                            var out = File(dir, name)
                            var n = 1
                            /* createNewFile is atomic: it succeeds only for a name nothing had, so the file is ours alone */
                            while (!out.createNewFile()) { out = File(dir, stem + " (" + n + ")" + ext); n++ }
                            /* the file at «out» is the one this call just created (the loop above picked a name nothing had).
                               Copy, then fingerprint it: any failure, including the hash read, removes only that file, so a
                               fresh export is never left on the phone without a record */
                            var sha = ""
                            try {
                                f.inputStream().use { i -> out.outputStream().use { o -> i.copyTo(o) } }
                                sha = sha256Of(out)
                            } catch (e: Exception) { out.delete(); throw e }
                            saved = "saved|Download/Scouts/" + out.name + "|" + out.absolutePath + "|" + out.name + "|-1|" + sha + "|" + out.lastModified()
                        }
                    } catch (e: Exception) { failure = e.message }
                    runOnUiThread { if (saved != null) result.success(saved) else result.error("failed", failure, null) }
                }.start()
                return@setMethodCallHandler
            }
            val bytes = call.argument<ByteArray>("bytes")
            val name = (call.argument<String>("name") ?: "scouts-card.png").replace(Regex("[^a-zA-Z0-9._-]"), "_")
            if (bytes == null) { result.error("missing", "Image missing", null); return@setMethodCallHandler }
            try {
                when(call.method) {
                    "shareImage" -> {
                        val dir=File(cacheDir,"cards");dir.mkdirs()
                        val file=File(dir,name);file.writeBytes(bytes)
                        val uri=FileProvider.getUriForFile(this,"$packageName.cards",file)
                        val intent=Intent(Intent.ACTION_SEND).apply { type="image/png";putExtra(Intent.EXTRA_STREAM,uri);addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION);clipData=android.content.ClipData.newRawUri("card",uri) }
                        startActivity(Intent.createChooser(intent,"مشاركة الكارت"));result.success("opened")
                    }
                    "saveImage", "savePdf" -> {
                        val pdf=call.method=="savePdf"
                        val mime=if(pdf)"application/pdf" else (call.argument<String>("mime") ?: "image/png")
                        if(Build.VERSION.SDK_INT>=29){
                            val values=ContentValues().apply {put(MediaStore.Images.Media.DISPLAY_NAME,name);put(MediaStore.Images.Media.MIME_TYPE,mime);put(MediaStore.Images.Media.RELATIVE_PATH,if(pdf)"Download/Scouts-QR-Cards" else "Pictures/Scouts");put(MediaStore.Images.Media.IS_PENDING,1)}
                            val uri=contentResolver.insert(if(pdf)MediaStore.Downloads.EXTERNAL_CONTENT_URI else MediaStore.Images.Media.EXTERNAL_CONTENT_URI,values) ?: throw Exception("insert failed")
                            try {contentResolver.openOutputStream(uri)?.use{it.write(bytes)} ?: throw Exception("write failed");values.clear();values.put(MediaStore.Images.Media.IS_PENDING,0);contentResolver.update(uri,values,null,null)
                                var shown=name
                                try{contentResolver.query(uri,arrayOf(MediaStore.MediaColumns.DISPLAY_NAME),null,null,null)?.use{c->if(c.moveToFirst())shown=c.getString(0)}}catch(e:Exception){}
                                notifyDone(uri,mime,shown,pdf);result.success("saved|"+uri.toString()+"|"+(if(pdf)"Download/Scouts-QR-Cards/" else "Pictures/Scouts/")+shown)}catch(e:Exception){contentResolver.delete(uri,null,null);throw e}
                        }else{
                            if(pendingResult!=null){result.error("busy","Save already open",null);return@setMethodCallHandler}
                            pendingBytes=bytes;pendingResult=result
                            startActivityForResult(Intent(Intent.ACTION_CREATE_DOCUMENT).apply{addCategory(Intent.CATEGORY_OPENABLE);type=mime;putExtra(Intent.EXTRA_TITLE,name)},4001)
                        }
                    }
                    else -> result.notImplemented()
                }
            } catch(e:Exception){pendingBytes=null;pendingResult=null;result.error("failed",e.message,null)}
        }
    }
    /* One recorded copy: prove it is still the object this app wrote, then remove it. Never guesses, and never
       reports an unchecked copy as removed. Runs off the main thread. */
    private fun deleteRecorded(ref: String, name: String, size: Long, sha: String, mt: Long): String {
        if (Build.VERSION.SDK_INT >= 29 && ref.startsWith(MediaStore.Downloads.EXTERNAL_CONTENT_URI.toString() + "/")) {
            val uri = Uri.parse(ref)
            val proj = arrayOf(MediaStore.MediaColumns.DISPLAY_NAME, MediaStore.MediaColumns.RELATIVE_PATH, MediaStore.MediaColumns.SIZE, MediaStore.MediaColumns.OWNER_PACKAGE_NAME)
            val c = try { contentResolver.query(uri, proj, null, null, null) }
                    catch (e: SecurityException) { return "denied" }
                    catch (e: Exception) { return "unknown" }
            /* a provider that cannot answer is not an absent file */
            if (c == null) return "unknown"
            var present = false
            var ok = false
            c.use { cur ->
                if (cur.moveToFirst()) {
                    present = true
                    /* a size is required: with none recorded there is no proof this is the row we wrote */
                    ok = cur.getString(0) == name && (cur.getString(1) ?: "").trimEnd('/') == "Download/Scouts" &&
                            cur.getString(3) == packageName && size > 0L && cur.getLong(2) == size
                }
            }
            /* no row for this uri is not proof the file is gone: a row can be invisible to us (another volume, a
               reset provider, a record restored onto a fresh install). Absence stays unverified, and the record is
               kept so the user can try again. */
            if (!present) return "unknown"
            if (!ok) return "mismatch"
            /* name, path, size and owner identify a row, not its bytes: the hash written at export time is the only
               proof the content is still the one this app put there. No hash, no delete. */
            if (sha.isEmpty()) return "unknown"
            val now = try { sha256Of(uri) } catch (e: Exception) { "" }
            if (now.isEmpty()) return "unknown"
            if (now != sha) return "mismatch"
            return if (contentResolver.delete(uri, null, null) > 0) "removed" else "denied"
        }
        /* Before Android 10 a file in Download/Scouts carries no owner: the path, the modification time and the
           bytes are all this app can see, and none of them proves who wrote the file. That is not enough to delete
           something the user can see in their Downloads folder, so the copy is left alone and the app says so. */
        val dir = File(Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_DOWNLOADS), "Scouts").canonicalFile
        val f = File(ref).canonicalFile
        if (f.parentFile != dir || f.name != name) return "mismatch"
        /* unmounted or unreadable storage makes every file look absent: that is not an observation either */
        if (Environment.getExternalStorageState() != Environment.MEDIA_MOUNTED) return "unknown"
        if (!dir.canRead()) return "unknown"
        /* not there while the storage is readable: observed, and reported as "not found", never as removed */
        if (!f.exists()) return "absent"
        return "manual"
    }
    private fun sha256Of(f: File): String {
        val md = java.security.MessageDigest.getInstance("SHA-256")
        f.inputStream().use { i -> val buf = ByteArray(65536); while (true) { val n = i.read(buf); if (n < 0) break; md.update(buf, 0, n) } }
        return md.digest().joinToString("") { "%02x".format(it) }
    }
    private fun sha256Of(uri: Uri): String {
        val md = java.security.MessageDigest.getInstance("SHA-256")
        val i = contentResolver.openInputStream(uri) ?: throw Exception("read failed")
        i.use { val buf = ByteArray(65536); while (true) { val n = it.read(buf); if (n < 0) break; md.update(buf, 0, n) } }
        return md.digest().joinToString("") { "%02x".format(it) }
    }
    /* one tag per copy, so a cancel can never take down an unrelated notification */
    private fun cancelSaved(ref: String) {
        try {
            val nm = getSystemService(android.content.Context.NOTIFICATION_SERVICE) as android.app.NotificationManager
            nm.cancel("scouts-exp:" + ref.hashCode(), 1)
        } catch (e: Exception) {}
    }
    private fun notifyDone(uri:Uri,mime:String,title:String,pdf:Boolean):Int{
        val tag = "scouts-exp:" + uri.toString().hashCode()
        try{
            val nm=getSystemService(android.content.Context.NOTIFICATION_SERVICE) as android.app.NotificationManager
            if(Build.VERSION.SDK_INT>=26)nm.createNotificationChannel(android.app.NotificationChannel("saved","الملفات المحفوظة",android.app.NotificationManager.IMPORTANCE_LOW))
            val vi=Intent(Intent.ACTION_VIEW).apply{setDataAndType(uri,mime);addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_ACTIVITY_NEW_TASK)}
            val flags=android.app.PendingIntent.FLAG_UPDATE_CURRENT or (if(Build.VERSION.SDK_INT>=23)android.app.PendingIntent.FLAG_IMMUTABLE else 0)
            val pi=android.app.PendingIntent.getActivity(this,tag.hashCode(),vi,flags)
            val b=if(Build.VERSION.SDK_INT>=26)android.app.Notification.Builder(this,"saved") else android.app.Notification.Builder(this)
            b.setSmallIcon(android.R.drawable.stat_sys_download_done).setContentTitle("اتنزّل ✓").setContentText(title+" · اضغط عشان تفتحه").setContentIntent(pi).setAutoCancel(true)
            nm.notify(tag,1,b.build())
            return 1
        }catch(e:Exception){}
        return -1
    }

    override fun onActivityResult(requestCode:Int,resultCode:Int,data:Intent?){
        super.onActivityResult(requestCode,resultCode,data)
        if(requestCode==4001){val result=pendingResult;val bytes=pendingBytes;pendingResult=null;pendingBytes=null
            try{if(resultCode==RESULT_OK&&data?.data!=null&&bytes!=null){contentResolver.openOutputStream(data.data!!)?.use{it.write(bytes)} ?: throw Exception("write failed");result?.success("saved|"+data.data!!.toString()+"|")}else result?.success("cancelled")}catch(e:Exception){result?.error("failed",e.message,null)}
        }
    }
}
