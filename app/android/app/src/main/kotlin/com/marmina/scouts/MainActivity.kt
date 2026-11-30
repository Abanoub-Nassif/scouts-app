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
                    "saveImage" -> {
                        if(Build.VERSION.SDK_INT>=29){
                            val values=ContentValues().apply {put(MediaStore.Images.Media.DISPLAY_NAME,name);put(MediaStore.Images.Media.MIME_TYPE,"image/png");put(MediaStore.Images.Media.RELATIVE_PATH,"Pictures/Scouts");put(MediaStore.Images.Media.IS_PENDING,1)}
                            val uri=contentResolver.insert(MediaStore.Images.Media.EXTERNAL_CONTENT_URI,values) ?: throw Exception("insert failed")
                            try {contentResolver.openOutputStream(uri)?.use{it.write(bytes)} ?: throw Exception("write failed");values.clear();values.put(MediaStore.Images.Media.IS_PENDING,0);contentResolver.update(uri,values,null,null);result.success("saved")}catch(e:Exception){contentResolver.delete(uri,null,null);throw e}
                        }else{
                            if(pendingResult!=null){result.error("busy","Save already open",null);return@setMethodCallHandler}
                            pendingBytes=bytes;pendingResult=result
                            startActivityForResult(Intent(Intent.ACTION_CREATE_DOCUMENT).apply{addCategory(Intent.CATEGORY_OPENABLE);type="image/png";putExtra(Intent.EXTRA_TITLE,name)},4001)
                        }
                    }
                    else -> result.notImplemented()
                }
            } catch(e:Exception){pendingBytes=null;pendingResult=null;result.error("failed",e.message,null)}
        }
    }
    override fun onActivityResult(requestCode:Int,resultCode:Int,data:Intent?){
        super.onActivityResult(requestCode,resultCode,data)
        if(requestCode==4001){val result=pendingResult;val bytes=pendingBytes;pendingResult=null;pendingBytes=null
            try{if(resultCode==RESULT_OK&&data?.data!=null&&bytes!=null){contentResolver.openOutputStream(data.data!!)?.use{it.write(bytes)} ?: throw Exception("write failed");result?.success("saved")}else result?.success("cancelled")}catch(e:Exception){result?.error("failed",e.message,null)}
        }
    }
}
