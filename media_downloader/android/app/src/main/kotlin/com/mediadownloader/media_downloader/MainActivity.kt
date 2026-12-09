package com.mediadownloader.media_downloader

import android.Manifest
import android.content.ContentValues
import android.content.Intent
import android.content.pm.PackageManager
import android.media.MediaScannerConnection
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.os.Handler
import android.os.Looper
import android.provider.MediaStore
import android.webkit.MimeTypeMap
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import com.yausername.ffmpeg.FFmpeg
import com.yausername.youtubedl_android.YoutubeDL
import com.yausername.youtubedl_android.YoutubeDLRequest
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileInputStream
import java.util.Collections
import java.util.concurrent.CountDownLatch
import java.util.concurrent.ExecutorService
import java.util.concurrent.Executors
import java.util.concurrent.TimeUnit

/**
 * Hosts the Flutter UI and bridges it to yt-dlp (via youtubedl-android) and ffmpeg.
 *
 * Method channel "media_downloader/ytdlp":
 *   init, getInfo, download, cancel, update, getSharedText, openFile, shareFile
 * Event channel "media_downloader/events": progress / done / error / cancelled / shared events.
 */
class MainActivity : FlutterActivity() {

    private val methodChannelName = "media_downloader/ytdlp"
    private val eventChannelName = "media_downloader/events"

    private val executor: ExecutorService = Executors.newCachedThreadPool()
    private val mainHandler = Handler(Looper.getMainLooper())
    private var eventSink: EventChannel.EventSink? = null

    @Volatile private var initialized = false
    private val initLock = Any()

    private var pendingSharedText: String? = null
    private val cancelledTasks: MutableSet<String> = Collections.synchronizedSet(mutableSetOf())

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        pendingSharedText = extractSharedText(intent)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, methodChannelName)
            .setMethodCallHandler { call, result -> handleMethod(call, result) }

        EventChannel(flutterEngine.dartExecutor.binaryMessenger, eventChannelName)
            .setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    eventSink = events
                }

                override fun onCancel(arguments: Any?) {
                    eventSink = null
                }
            })
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        extractSharedText(intent)?.let { text ->
            emit(mapOf("type" to "shared", "text" to text))
        }
    }

    private fun extractSharedText(intent: Intent?): String? {
        if (intent == null) return null
        return when (intent.action) {
            Intent.ACTION_SEND -> intent.getStringExtra(Intent.EXTRA_TEXT)
            Intent.ACTION_VIEW -> intent.dataString
            else -> null
        }
    }

    private fun handleMethod(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "init" -> runAsync(result) {
                ensureInitialized()
                requestLegacyStoragePermissionIfNeeded()
                mapOf("version" to (YoutubeDL.getInstance().version(applicationContext) ?: "unknown"))
            }

            "getInfo" -> {
                val url = call.argument<String>("url")
                if (url.isNullOrBlank()) {
                    result.error("bad_args", "url is required", null)
                    return
                }
                runAsync(result) {
                    ensureInitialized()
                    val request = YoutubeDLRequest(url.trim())
                    request.addOption("--dump-single-json")
                    request.addOption("--no-playlist")
                    request.addOption("--no-warnings")
                    YoutubeDL.getInstance().execute(request).out
                }
            }

            "download" -> {
                val taskId = call.argument<String>("taskId")
                val url = call.argument<String>("url")
                val options = call.argument<List<List<String>>>("options") ?: emptyList()
                if (taskId.isNullOrBlank() || url.isNullOrBlank()) {
                    result.error("bad_args", "taskId and url are required", null)
                    return
                }
                startDownload(taskId, url.trim(), options)
                result.success(null)
            }

            "cancel" -> {
                val taskId = call.argument<String>("taskId")
                if (taskId != null) {
                    cancelledTasks.add(taskId)
                    YoutubeDL.getInstance().destroyProcessById(taskId)
                }
                result.success(null)
            }

            "update" -> runAsync(result) {
                ensureInitialized()
                val status = YoutubeDL.getInstance()
                    .updateYoutubeDL(applicationContext, YoutubeDL.UpdateChannel.STABLE)
                mapOf(
                    "status" to (status?.name ?: "UNKNOWN"),
                    "version" to (YoutubeDL.getInstance().version(applicationContext) ?: "unknown"),
                )
            }

            "getSharedText" -> {
                val text = pendingSharedText
                pendingSharedText = null
                result.success(text)
            }

            "openFile" -> {
                val uri = call.argument<String>("uri")
                val mime = call.argument<String>("mime") ?: "*/*"
                try {
                    val view = Intent(Intent.ACTION_VIEW).apply {
                        setDataAndType(Uri.parse(uri), mime)
                        addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                    }
                    startActivity(Intent.createChooser(view, "Open with"))
                    result.success(true)
                } catch (e: Exception) {
                    result.error("open_failed", e.message, null)
                }
            }

            "shareFile" -> {
                val uri = call.argument<String>("uri")
                val mime = call.argument<String>("mime") ?: "*/*"
                try {
                    val send = Intent(Intent.ACTION_SEND).apply {
                        type = mime
                        putExtra(Intent.EXTRA_STREAM, Uri.parse(uri))
                        addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                    }
                    startActivity(Intent.createChooser(send, "Share"))
                    result.success(true)
                } catch (e: Exception) {
                    result.error("share_failed", e.message, null)
                }
            }

            else -> result.notImplemented()
        }
    }

    private fun ensureInitialized() {
        if (initialized) return
        synchronized(initLock) {
            if (initialized) return
            YoutubeDL.getInstance().init(applicationContext)
            FFmpeg.getInstance().init(applicationContext)
            initialized = true
        }
    }

    private fun runAsync(result: MethodChannel.Result, block: () -> Any?) {
        executor.execute {
            try {
                val value = block()
                mainHandler.post { result.success(value) }
            } catch (e: Throwable) {
                mainHandler.post { result.error("ytdlp_error", cleanError(e.message), null) }
            }
        }
    }

    private fun startDownload(taskId: String, url: String, options: List<List<String>>) {
        executor.execute {
            val workDir = File(cacheDir, "downloads/$taskId")
            try {
                ensureInitialized()
                workDir.deleteRecursively()
                workDir.mkdirs()

                val request = YoutubeDLRequest(url)
                request.addOption("--no-playlist")
                request.addOption("--no-mtime")
                request.addOption("--newline")
                request.addOption("-P", workDir.absolutePath)
                request.addOption("-o", "%(title).120B [%(id)s].%(ext)s")
                for (opt in options) {
                    when (opt.size) {
                        1 -> request.addOption(opt[0])
                        2 -> request.addOption(opt[0], opt[1])
                    }
                }

                var lastEmit = 0L
                YoutubeDL.getInstance().execute(request, taskId) { progress, eta, line ->
                    val now = System.currentTimeMillis()
                    if (now - lastEmit > 250 || progress >= 100f) {
                        lastEmit = now
                        emit(
                            mapOf(
                                "type" to "progress",
                                "taskId" to taskId,
                                "progress" to progress.toDouble(),
                                "eta" to eta,
                                "line" to line,
                            )
                        )
                    }
                }

                emit(mapOf("type" to "progress", "taskId" to taskId, "progress" to 100.0, "eta" to 0L, "line" to "Saving…"))

                val outputs = workDir.listFiles()
                    ?.filter { it.isFile && !it.name.endsWith(".part") && !it.name.endsWith(".ytdl") }
                    ?: emptyList()
                if (outputs.isEmpty()) throw IllegalStateException("yt-dlp finished but produced no file")

                val saved = outputs.map { saveToPublicStorage(it) }
                emit(mapOf("type" to "done", "taskId" to taskId, "files" to saved))
            } catch (e: Throwable) {
                if (cancelledTasks.remove(taskId) || e is YoutubeDL.CanceledException) {
                    emit(mapOf("type" to "cancelled", "taskId" to taskId))
                } else {
                    emit(mapOf("type" to "error", "taskId" to taskId, "message" to cleanError(e.message)))
                }
            } finally {
                workDir.deleteRecursively()
            }
        }
    }

    /** Copies [file] into Downloads/MediaDownloader and returns {name, uri, mime, size}. */
    private fun saveToPublicStorage(file: File): Map<String, Any> {
        val mime = mimeFor(file.name)
        val uri: Uri = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            val values = ContentValues().apply {
                put(MediaStore.MediaColumns.DISPLAY_NAME, file.name)
                put(MediaStore.MediaColumns.MIME_TYPE, mime)
                put(MediaStore.MediaColumns.RELATIVE_PATH, Environment.DIRECTORY_DOWNLOADS + "/MediaDownloader")
                put(MediaStore.MediaColumns.IS_PENDING, 1)
            }
            val resolver = contentResolver
            val target = resolver.insert(MediaStore.Downloads.EXTERNAL_CONTENT_URI, values)
                ?: throw IllegalStateException("Could not create file in Downloads")
            val out = resolver.openOutputStream(target)
                ?: throw IllegalStateException("Could not write file in Downloads")
            out.use { o -> FileInputStream(file).use { input -> input.copyTo(o) } }
            values.clear()
            values.put(MediaStore.MediaColumns.IS_PENDING, 0)
            resolver.update(target, values, null, null)
            target
        } else {
            @Suppress("DEPRECATION")
            val dir = File(Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_DOWNLOADS), "MediaDownloader")
            dir.mkdirs()
            val dest = uniqueFile(dir, file.name)
            file.copyTo(dest, overwrite = false)
            scanFile(dest, mime) ?: Uri.fromFile(dest)
        }
        return mapOf("name" to file.name, "uri" to uri.toString(), "mime" to mime, "size" to file.length())
    }

    private fun uniqueFile(dir: File, name: String): File {
        var candidate = File(dir, name)
        var i = 1
        val base = name.substringBeforeLast('.')
        val ext = name.substringAfterLast('.', "")
        while (candidate.exists()) {
            candidate = File(dir, if (ext.isEmpty()) "$base ($i)" else "$base ($i).$ext")
            i++
        }
        return candidate
    }

    private fun scanFile(file: File, mime: String): Uri? {
        val latch = CountDownLatch(1)
        var scanned: Uri? = null
        MediaScannerConnection.scanFile(applicationContext, arrayOf(file.absolutePath), arrayOf(mime)) { _, uri ->
            scanned = uri
            latch.countDown()
        }
        latch.await(10, TimeUnit.SECONDS)
        return scanned
    }

    private fun mimeFor(name: String): String {
        return when (val ext = name.substringAfterLast('.', "").lowercase()) {
            "mkv" -> "video/x-matroska"
            "opus" -> "audio/ogg"
            "m4a" -> "audio/mp4"
            else -> MimeTypeMap.getSingleton().getMimeTypeFromExtension(ext) ?: "application/octet-stream"
        }
    }

    private fun requestLegacyStoragePermissionIfNeeded() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) return
        val perm = Manifest.permission.WRITE_EXTERNAL_STORAGE
        if (ContextCompat.checkSelfPermission(this, perm) != PackageManager.PERMISSION_GRANTED) {
            mainHandler.post { ActivityCompat.requestPermissions(this, arrayOf(perm), 1001) }
        }
    }

    private fun emit(event: Map<String, Any?>) {
        mainHandler.post { eventSink?.success(event) }
    }

    private fun cleanError(message: String?): String {
        if (message.isNullOrBlank()) return "Unknown error"
        val lines = message.lines().filter { it.isNotBlank() }
        val errorLine = lines.lastOrNull { it.contains("ERROR:") }
        return (errorLine ?: lines.lastOrNull() ?: message).trim()
    }

    override fun onDestroy() {
        executor.shutdown()
        super.onDestroy()
    }
}
