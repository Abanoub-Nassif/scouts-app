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
                                notifyDone(uri, mime, name, true)
                                saved = "saved|Download/Scouts/" + name
                            } catch (e: Exception) { contentResolver.delete(uri, null, null); throw e }
                        } else {
                            val dir = File(Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_DOWNLOADS), "Scouts"); dir.mkdirs()
                            val out = File(dir, name)
                            f.inputStream().use { i -> out.outputStream().use { o -> i.copyTo(o) } }
                            saved = "saved|Download/Scouts/" + name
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
    private fun notifyDone(uri:Uri,mime:String,title:String,pdf:Boolean){
        try{
            val nm=getSystemService(android.content.Context.NOTIFICATION_SERVICE) as android.app.NotificationManager
            if(Build.VERSION.SDK_INT>=26)nm.createNotificationChannel(android.app.NotificationChannel("saved","الملفات المحفوظة",android.app.NotificationManager.IMPORTANCE_LOW))
            val vi=Intent(Intent.ACTION_VIEW).apply{setDataAndType(uri,mime);addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_ACTIVITY_NEW_TASK)}
            val flags=android.app.PendingIntent.FLAG_UPDATE_CURRENT or (if(Build.VERSION.SDK_INT>=23)android.app.PendingIntent.FLAG_IMMUTABLE else 0)
            val pi=android.app.PendingIntent.getActivity(this,(System.currentTimeMillis()%100000).toInt(),vi,flags)
            val b=if(Build.VERSION.SDK_INT>=26)android.app.Notification.Builder(this,"saved") else android.app.Notification.Builder(this)
            b.setSmallIcon(android.R.drawable.stat_sys_download_done).setContentTitle("اتنزّل ✓").setContentText(title+" · اضغط عشان تفتحه").setContentIntent(pi).setAutoCancel(true)
            nm.notify((System.currentTimeMillis()%100000).toInt(),b.build())
        }catch(e:Exception){}
    }

    override fun onActivityResult(requestCode:Int,resultCode:Int,data:Intent?){
        super.onActivityResult(requestCode,resultCode,data)
        if(requestCode==4001){val result=pendingResult;val bytes=pendingBytes;pendingResult=null;pendingBytes=null
            try{if(resultCode==RESULT_OK&&data?.data!=null&&bytes!=null){contentResolver.openOutputStream(data.data!!)?.use{it.write(bytes)} ?: throw Exception("write failed");result?.success("saved|"+data.data!!.toString()+"|")}else result?.success("cancelled")}catch(e:Exception){result?.error("failed",e.message,null)}
        }
    }
}
