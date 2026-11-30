package com.forcefastener.ratebook

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.ClipData
import android.content.ContentValues
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.provider.MediaStore
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File

/**
 * The Flutter app, plus a small "device" channel (lib/platform/device.dart) for what Flutter
 * can't do on its own: share files with other apps, save files to Downloads, pick a backup
 * file, and open WhatsApp links.
 */
class MainActivity : FlutterActivity() {
    private var pendingPick: MethodChannel.Result? = null
    private var pendingSave: MethodChannel.Result? = null
    private var pendingSaveFile: File? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
            onCall(call, result)
        }
    }

    private fun onCall(call: MethodCall, result: MethodChannel.Result) {
        try {
            when (call.method) {
                "dirs" -> result.success(mapOf("files" to filesDir.absolutePath, "cache" to cacheDir.absolutePath))
                "shareFiles" -> {
                    val paths = call.argument<List<String>>("paths") ?: emptyList()
                    val mime = call.argument<String>("mime") ?: "*/*"
                    shareFiles(paths, mime, call.argument<String>("text"))
                    result.success(true)
                }
                "openUrl" -> result.success(openUrl(call.argument<String>("url") ?: ""))
                "saveFile" -> {
                    val path = call.argument<String>("path") ?: ""
                    val name = call.argument<String>("name") ?: File(path).name
                    val mime = call.argument<String>("mime") ?: "application/octet-stream"
                    saveFile(File(path), name, mime, result)
                }
                "pickFile" -> pickFile(result)
                else -> result.notImplemented()
            }
        } catch (e: Exception) {
            result.error("failed", e.message, null)
        }
    }

    /** Opens the share sheet (WhatsApp, Drive, Gmail…) with files from the app's cache folder. */
    private fun shareFiles(paths: List<String>, mime: String, text: String?) {
        if (paths.isEmpty()) return
        val authority = "$packageName.files"
        val uris = ArrayList<Uri>()
        for (p in paths) uris.add(FileProvider.getUriForFile(this, authority, File(p)))
        val intent: Intent
        if (uris.size == 1) {
            intent = Intent(Intent.ACTION_SEND)
            intent.putExtra(Intent.EXTRA_STREAM, uris[0])
        } else {
            intent = Intent(Intent.ACTION_SEND_MULTIPLE)
            intent.putParcelableArrayListExtra(Intent.EXTRA_STREAM, uris)
        }
        intent.type = mime
        if (!text.isNullOrEmpty()) intent.putExtra(Intent.EXTRA_TEXT, text)
        val clip = ClipData.newRawUri("", uris[0])
        for (i in 1 until uris.size) clip.addItem(ClipData.Item(uris[i]))
        intent.clipData = clip
        intent.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
        startActivity(Intent.createChooser(intent, null))
    }

    private fun openUrl(url: String): Boolean {
        return try {
            startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(url)))
            true
        } catch (e: ActivityNotFoundException) {
            false
        }
    }

    /**
     * Saves a file to the phone. Android 10 and newer: straight into Downloads, answers "downloads".
     * Older phones: the system "save as" screen, answers "picked", or null when cancelled.
     */
    private fun saveFile(file: File, name: String, mime: String, result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            val resolver = contentResolver
            val values = ContentValues()
            values.put(MediaStore.MediaColumns.DISPLAY_NAME, name)
            values.put(MediaStore.MediaColumns.MIME_TYPE, mime)
            values.put(MediaStore.MediaColumns.RELATIVE_PATH, Environment.DIRECTORY_DOWNLOADS)
            values.put(MediaStore.MediaColumns.IS_PENDING, 1)
            val uri = resolver.insert(MediaStore.Downloads.EXTERNAL_CONTENT_URI, values)
            if (uri == null) {
                result.error("failed", "Downloads is not available", null)
                return
            }
            val out = resolver.openOutputStream(uri)
            if (out == null) {
                resolver.delete(uri, null, null)
                result.error("failed", "Downloads is not writable", null)
                return
            }
            out.use { o -> file.inputStream().use { it.copyTo(o) } }
            val done = ContentValues()
            done.put(MediaStore.MediaColumns.IS_PENDING, 0)
            resolver.update(uri, done, null, null)
            result.success("downloads")
            return
        }
        if (pendingSave != null) {
            result.error("busy", "Already saving a file", null)
            return
        }
        val intent = Intent(Intent.ACTION_CREATE_DOCUMENT)
        intent.addCategory(Intent.CATEGORY_OPENABLE)
        intent.type = mime
        intent.putExtra(Intent.EXTRA_TITLE, name)
        pendingSave = result
        pendingSaveFile = file
        try {
            startActivityForResult(intent, SAVE_REQUEST)
        } catch (e: ActivityNotFoundException) {
            pendingSave = null
            pendingSaveFile = null
            result.error("failed", e.message, null)
        }
    }

    /** Lets the person pick a file (a backup); answers its bytes, or null when cancelled. */
    private fun pickFile(result: MethodChannel.Result) {
        if (pendingPick != null) {
            result.error("busy", "Already picking a file", null)
            return
        }
        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT)
        intent.addCategory(Intent.CATEGORY_OPENABLE)
        intent.type = "*/*"
        pendingPick = result
        try {
            startActivityForResult(intent, PICK_REQUEST)
        } catch (e: ActivityNotFoundException) {
            pendingPick = null
            result.error("failed", e.message, null)
        }
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == PICK_REQUEST) {
            val result = pendingPick ?: return
            pendingPick = null
            val uri = data?.data
            if (resultCode != Activity.RESULT_OK || uri == null) {
                result.success(null)
                return
            }
            try {
                val input = contentResolver.openInputStream(uri)
                if (input == null) {
                    result.error("failed", "Can't open the file", null)
                    return
                }
                val bytes = input.use { it.readBytes() }
                result.success(bytes)
            } catch (e: Exception) {
                result.error("failed", e.message, null)
            }
        } else if (requestCode == SAVE_REQUEST) {
            val result = pendingSave ?: return
            val file = pendingSaveFile
            pendingSave = null
            pendingSaveFile = null
            val uri = data?.data
            if (resultCode != Activity.RESULT_OK || uri == null || file == null) {
                result.success(null)
                return
            }
            try {
                val out = contentResolver.openOutputStream(uri)
                if (out == null) {
                    result.error("failed", "Can't write the file", null)
                    return
                }
                out.use { o -> file.inputStream().use { it.copyTo(o) } }
                result.success("picked")
            } catch (e: Exception) {
                result.error("failed", e.message, null)
            }
        }
    }

    companion object {
        private const val CHANNEL = "force_fastener/device"
        private const val PICK_REQUEST = 4101
        private const val SAVE_REQUEST = 4102
    }
}
