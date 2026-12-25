package com.cutcraft.video_editor

import android.content.Context
import android.content.Intent
import android.content.ContentValues
import android.media.MediaScannerConnection
import android.os.Environment
import android.provider.MediaStore
import android.provider.Settings
import androidx.core.content.FileProvider
import android.view.WindowManager
import android.os.PowerManager
import android.app.Activity
import android.graphics.Bitmap
import android.media.MediaCodec
import android.media.MediaCodecList
import android.media.MediaExtractor
import android.media.MediaFormat
import android.media.MediaMetadataRetriever
import kotlin.math.abs
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import androidx.media3.common.Effect
import androidx.media3.common.MediaItem
import androidx.media3.common.MimeTypes
import androidx.media3.common.util.UnstableApi
import androidx.media3.effect.Contrast
import androidx.media3.effect.HslAdjustment
import androidx.media3.effect.Presentation
import androidx.media3.effect.RgbFilter
import androidx.media3.effect.SpeedChangeEffect
import androidx.media3.transformer.Composition
import androidx.media3.transformer.EditedMediaItem
import androidx.media3.transformer.EditedMediaItemSequence
import androidx.media3.transformer.Effects
import androidx.media3.transformer.ExportException
import androidx.media3.transformer.ExportResult
import androidx.media3.transformer.ProgressHolder
import androidx.media3.transformer.DefaultEncoderFactory
import androidx.media3.transformer.Transformer
import androidx.media3.transformer.VideoEncoderSettings
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.io.File
import java.util.concurrent.Executors

@UnstableApi
class VideoEnginePlugin(
    private val context: Context,
    messenger: BinaryMessenger,
) : MethodChannel.MethodCallHandler, EventChannel.StreamHandler {

    companion object {
        private const val METHOD_CHANNEL = "com.cutcraft.video_editor/engine"
        private const val PROGRESS_CHANNEL = "com.cutcraft.video_editor/export_progress"
    }

    private val mainHandler = Handler(Looper.getMainLooper())
    private val worker = Executors.newSingleThreadExecutor()
    private var progressSink: EventChannel.EventSink? = null
    private var activeTransformer: Transformer? = null
    private var progressRunnable: Runnable? = null
    private var exportWakeLock: PowerManager.WakeLock? = null

    init {
        MethodChannel(messenger, METHOD_CHANNEL).setMethodCallHandler(this)
        EventChannel(messenger, PROGRESS_CHANNEL).setStreamHandler(this)
    }

    override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
        progressSink = events
    }

    override fun onCancel(arguments: Any?) {
        progressSink = null
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "getDeviceCapabilities" -> result.success(queryHardwareCapabilities())
            "getMediaMetadata" -> {
                val path = call.argument<String>("path")
                if (path.isNullOrEmpty()) {
                    result.error("INVALID_ARGS", "Missing video path", null)
                    return
                }
                worker.execute {
                    val meta = readMetadata(path)
                    mainHandler.post { result.success(meta) }
                }
            }
            "generateThumbnails" -> {
                val path = call.argument<String>("path") ?: ""
                val count = call.argument<Int>("count") ?: 8
                val width = call.argument<Int>("width") ?: 120
                val height = call.argument<Int>("height") ?: 68
                worker.execute {
                    val frames = extractThumbnails(path, count, width, height)
                    mainHandler.post { result.success(frames) }
                }
            }
            "extractAudioWaveform" -> {
                val path = call.argument<String>("path") ?: ""
                val sampleCount = call.argument<Int>("sampleCount") ?: 72
                worker.execute {
                    val peaks = extractAudioWaveform(path, sampleCount)
                    mainHandler.post { result.success(peaks) }
                }
            }
            "exportVideo" -> handleExport(call, result)
            "setKeepAwake" -> {
                val enabled = call.argument<Boolean>("enabled") ?: false
                mainHandler.post {
                    val act = context as? Activity
                    if (enabled) {
                        act?.window?.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                    } else {
                        act?.window?.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                    }
                }
                result.success(null)
            }
            "cancelExport" -> {
                cancelActiveExport()
                result.success(null)
            }
            "getCacheDir" -> {
                result.success(context.cacheDir.absolutePath)
            }
            "saveToGallery" -> {
                val path = call.argument<String>("path")
                if (path.isNullOrEmpty()) {
                    result.error("INVALID_ARGS", "Missing video path", null)
                    return
                }
                worker.execute {
                    val savedMsg = saveVideoToGallery(path)
                    mainHandler.post { result.success(savedMsg) }
                }
            }
            "getCacheSizeBytes" -> {
                worker.execute {
                    val bytes = folderSize(context.cacheDir) + folderSize(context.externalCacheDir)
                    mainHandler.post { result.success(bytes) }
                }
            }
            "clearAppCache" -> {
                worker.execute {
                    val before = folderSize(context.cacheDir) + folderSize(context.externalCacheDir)
                    clearDirContents(context.cacheDir)
                    clearDirContents(context.externalCacheDir)
                    val after = folderSize(context.cacheDir) + folderSize(context.externalCacheDir)
                    val freed = (before - after).coerceAtLeast(0L)
                    mainHandler.post { result.success(freed) }
                }
            }
            "installApk" -> {
                val apkPath = call.argument<String>("path")
                if (apkPath.isNullOrEmpty()) {
                    result.error("INVALID_ARGS", "Missing APK path", null)
                    return
                }
                mainHandler.post {
                    try {
                        val file = File(apkPath)
                        if (!file.exists()) {
                            result.error("NOT_FOUND", "APK file not found", null)
                            return@post
                        }
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
                            !context.packageManager.canRequestPackageInstalls()
                        ) {
                            val permIntent = Intent(
                                Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                                Uri.parse("package:${context.packageName}")
                            ).apply {
                                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            }
                            context.startActivity(permIntent)
                            result.success("PERMISSION_REQUIRED")
                            return@post
                        }
                        val uri = FileProvider.getUriForFile(
                            context,
                            "${context.packageName}.fileprovider",
                            file
                        )
                        val installIntent = Intent(Intent.ACTION_VIEW).apply {
                            setDataAndType(uri, "application/vnd.android.package-archive")
                            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                        }
                        context.startActivity(installIntent)
                        result.success("STARTED")
                    } catch (e: Exception) {
                        result.error("INSTALL_ERROR", e.message, null)
                    }
                }
            }
            else -> result.notImplemented()
        }
    }

    private fun queryHardwareCapabilities(): Map<String, Any> {
        val codecList = MediaCodecList(MediaCodecList.REGULAR_CODECS)
        var maxHeight = 1080
        var supportsHevc = false
        var supports4k60 = false

        for (info in codecList.codecInfos) {
            if (!info.isEncoder) continue
            for (type in info.supportedTypes) {
                val caps = runCatching { info.getCapabilitiesForType(type) }.getOrNull() ?: continue
                val videoCaps = caps.videoCapabilities ?: continue

                if (type.equals(MimeTypes.VIDEO_H265, ignoreCase = true)) {
                    supportsHevc = true
                }
                if (type.equals(MimeTypes.VIDEO_H264, ignoreCase = true) ||
                    type.equals(MimeTypes.VIDEO_H265, ignoreCase = true)
                ) {
                    if (videoCaps.isSizeSupported(3840, 2160)) {
                        maxHeight = maxOf(maxHeight, 2160)
                        if (videoCaps.areSizeAndRateSupported(3840, 2160, 60.0)) {
                            supports4k60 = true
                        }
                    } else if (videoCaps.isSizeSupported(2560, 1440)) {
                        maxHeight = maxOf(maxHeight, 1440)
                    } else if (videoCaps.isSizeSupported(1920, 1080)) {
                        maxHeight = maxOf(maxHeight, 1080)
                    }
                }
            }
        }

        return mapOf(
            "maxSupportedHeight" to maxHeight,
            "supportsHevcEncoding" to supportsHevc,
            "supports60Fps4k" to supports4k60,
            "deviceModel" to "${Build.MANUFACTURER} ${Build.MODEL}",
        )
    }

    private fun readMetadata(path: String): Map<String, Any> {
        val retriever = MediaMetadataRetriever()
        return try {
            retriever.setDataSource(path)
            val width = retriever.extractMetadata(MediaMetadataRetriever.METADATA_KEY_VIDEO_WIDTH)?.toIntOrNull() ?: 1080
            val height = retriever.extractMetadata(MediaMetadataRetriever.METADATA_KEY_VIDEO_HEIGHT)?.toIntOrNull() ?: 1920
            val durationMs = retriever.extractMetadata(MediaMetadataRetriever.METADATA_KEY_DURATION)?.toLongOrNull() ?: 0L
            val rotation = retriever.extractMetadata(MediaMetadataRetriever.METADATA_KEY_VIDEO_ROTATION)?.toIntOrNull() ?: 0
            val bitrate = retriever.extractMetadata(MediaMetadataRetriever.METADATA_KEY_BITRATE)?.toIntOrNull() ?: 0
            mapOf(
                "width" to width,
                "height" to height,
                "durationMs" to durationMs,
                "rotation" to rotation,
                "bitrateBps" to bitrate,
            )
        } catch (_: Exception) {
            mapOf("width" to 1080, "height" to 1920, "durationMs" to 0L, "rotation" to 0, "bitrateBps" to 0)
        } finally {
            runCatching { retriever.release() }
        }
    }

    private fun extractThumbnails(path: String, count: Int, width: Int, height: Int): List<ByteArray> {
        val frames = mutableListOf<ByteArray>()
        val retriever = MediaMetadataRetriever()
        try {
            retriever.setDataSource(path)
            val durationMs = retriever.extractMetadata(MediaMetadataRetriever.METADATA_KEY_DURATION)?.toLongOrNull() ?: return frames
            if (durationMs <= 0 || count <= 0) return frames

            val stepUs = (durationMs * 1000L) / count
            for (i in 0 until count) {
                val timeUs = i * stepUs
                val bmp = retriever.getFrameAtTime(timeUs, MediaMetadataRetriever.OPTION_CLOSEST_SYNC) ?: continue
                val scaled = Bitmap.createScaledBitmap(bmp, width, height, true)
                val out = ByteArrayOutputStream()
                scaled.compress(Bitmap.CompressFormat.JPEG, 70, out)
                frames.add(out.toByteArray())
                if (scaled != bmp) scaled.recycle()
                bmp.recycle()
            }
        } catch (_: Exception) {
            // Return whatever frames were extracted.
        } finally {
            runCatching { retriever.release() }
        }
        return frames
    }

    private fun extractAudioWaveform(path: String, sampleCount: Int): List<Double> {
        if (path.isEmpty() || sampleCount <= 0) return emptyList()
        val extractor = MediaExtractor()
        return try {
            extractor.setDataSource(path)
            var audioTrackIndex = -1
            var format: MediaFormat? = null
            for (i in 0 until extractor.trackCount) {
                val trackFormat = extractor.getTrackFormat(i)
                val mime = trackFormat.getString(MediaFormat.KEY_MIME) ?: ""
                if (mime.startsWith("audio/")) {
                    audioTrackIndex = i
                    format = trackFormat
                    break
                }
            }
            if (audioTrackIndex < 0 || format == null) return emptyList()

            extractor.selectTrack(audioTrackIndex)
            val mime = format.getString(MediaFormat.KEY_MIME) ?: return emptyList()
            val codec = MediaCodec.createDecoderByType(mime)
            codec.configure(format, null, null, 0)
            codec.start()

            val amplitudes = mutableListOf<Double>()
            val info = MediaCodec.BufferInfo()
            var isEos = false
            var decodedFrames = 0
            val maxDecodedFrames = 1600

            while (!isEos && decodedFrames < maxDecodedFrames) {
                val inIdx = codec.dequeueInputBuffer(5000)
                if (inIdx >= 0) {
                    val inBuf = codec.getInputBuffer(inIdx) ?: continue
                    val size = extractor.readSampleData(inBuf, 0)
                    if (size < 0) {
                        codec.queueInputBuffer(inIdx, 0, 0, 0, MediaCodec.BUFFER_FLAG_END_OF_STREAM)
                        isEos = true
                    } else {
                        codec.queueInputBuffer(inIdx, 0, size, extractor.sampleTime, 0)
                        extractor.advance()
                    }
                }
                val outIdx = codec.dequeueOutputBuffer(info, 5000)
                if (outIdx >= 0) {
                    val outBuf = codec.getOutputBuffer(outIdx)
                    if (outBuf != null && info.size > 0) {
                        outBuf.position(info.offset)
                        outBuf.limit(info.offset + info.size)
                        val shortBuf = outBuf.asShortBuffer()
                        var peak = 0
                        while (shortBuf.hasRemaining()) {
                            val s = abs(shortBuf.get().toInt())
                            if (s > peak) peak = s
                        }
                        amplitudes.add((peak / 32768.0).coerceIn(0.04, 1.0))
                        decodedFrames++
                    }
                    codec.releaseOutputBuffer(outIdx, false)
                }
            }
            codec.stop()
            codec.release()

            if (amplitudes.isEmpty()) return emptyList()
            val bucketSize = (amplitudes.size.toDouble() / sampleCount).coerceAtLeast(1.0)
            List(sampleCount) { i ->
                val start = (i * bucketSize).toInt().coerceAtMost(amplitudes.lastIndex)
                val end = (((i + 1) * bucketSize).toInt()).coerceIn(start + 1, amplitudes.size)
                var maxAmp = 0.04
                for (j in start until end) {
                    if (amplitudes[j] > maxAmp) maxAmp = amplitudes[j]
                }
                maxAmp
            }
        } catch (_: Exception) {
            emptyList()
        } finally {
            runCatching { extractor.release() }
        }
    }

    @Suppress("UNCHECKED_CAST")
    private fun handleExport(call: MethodCall, result: MethodChannel.Result) {
        val projectMap = call.argument<Map<String, Any>>("project")
        val exportMap = call.argument<Map<String, Any>>("exportConfig")
        val outputPath = call.argument<String>("outputPath")

        if (projectMap == null || exportMap == null || outputPath.isNullOrEmpty()) {
            result.error("INVALID_ARGS", "Missing export parameters", null)
            return
        }

        val clips = projectMap["clips"] as? List<Map<String, Any>> ?: emptyList()
        if (clips.isEmpty()) {
            result.error("EMPTY_TIMELINE", "No clips in project timeline", null)
            return
        }

        val targetHeight = (exportMap["height"] as? Number)?.toInt() ?: 1080
        val codecMime = (exportMap["codec"] as? String) ?: MimeTypes.VIDEO_H264
        val targetVideoBitrateBps = (exportMap["videoBitrateBps"] as? Number)?.toInt() ?: 4_000_000
        val adjustments = projectMap["adjustments"] as? Map<String, Any>
        val filterPreset = adjustments?.get("filterPreset") as? String ?: "none"

        val editedItems = clips.map { clip ->
            val srcPath = clip["sourcePath"] as String
            val trimStartMs = (clip["trimStartMs"] as Number).toLong()
            val trimEndMs = (clip["trimEndMs"] as Number).toLong()
            val speed = (clip["speed"] as? Number)?.toFloat() ?: 1.0f
            val isMuted = (clip["isMuted"] as? Boolean) ?: false

            val mediaItem = MediaItem.Builder()
                .setUri(Uri.fromFile(File(srcPath)))
                .setClippingConfiguration(
                    MediaItem.ClippingConfiguration.Builder()
                        .setStartPositionMs(trimStartMs)
                        .setEndPositionMs(trimEndMs)
                        .build()
                )
                .build()

            val videoEffects = mutableListOf<Effect>(
                Presentation.createForHeight(targetHeight)
            )
            if (speed != 1.0f) {
                videoEffects.add(SpeedChangeEffect(speed))
            }
            when (filterPreset) {
                "mono" -> videoEffects.add(RgbFilter.createGrayscaleFilter())
                "vivid" -> {
                    videoEffects.add(Contrast(0.15f))
                    videoEffects.add(HslAdjustment.Builder().adjustSaturation(35f).build())
                }
                "cinema" -> {
                    videoEffects.add(Contrast(0.22f))
                    videoEffects.add(HslAdjustment.Builder().adjustSaturation(-15f).build())
                }
            }

            EditedMediaItem.Builder(mediaItem)
                .setRemoveAudio(isMuted)
                .setEffects(Effects(emptyList(), videoEffects))
                .build()
        }

        val sequence = EditedMediaItemSequence.Builder(editedItems).build()
        val composition = Composition.Builder(listOf(sequence)).build()

        cancelActiveExport()

        val encoderFactory = DefaultEncoderFactory.Builder(context)
            .setRequestedVideoEncoderSettings(
                VideoEncoderSettings.Builder()
                    .setBitrate(targetVideoBitrateBps)
                    .build()
            )
            .build()

        val transformer = Transformer.Builder(context)
            .setVideoMimeType(codecMime)
            .setAudioMimeType(MimeTypes.AUDIO_AAC)
            .setEncoderFactory(encoderFactory)
            .addListener(object : Transformer.Listener {
                override fun onCompleted(composition: Composition, exportResult: ExportResult) {
                    stopProgressPolling()
                    releaseExportWakeLock()
                    emitProgress(1.0, "completed", outputPath, null)
                }

                override fun onError(
                    composition: Composition,
                    exportResult: ExportResult,
                    exportException: ExportException,
                ) {
                    stopProgressPolling()
                    releaseExportWakeLock()
                    emitProgress(0.0, "error", null, exportException.message ?: "Export failed")
                }
            })
            .build()

        activeTransformer = transformer
        File(outputPath).parentFile?.mkdirs()
        acquireExportWakeLock()
        transformer.start(composition, outputPath)
        startProgressPolling(transformer)
        result.success(outputPath)
    }

    private fun startProgressPolling(transformer: Transformer) {
        stopProgressPolling()
        val holder = ProgressHolder()
        val runnable = object : Runnable {
            override fun run() {
                val state = transformer.getProgress(holder)
                if (state == Transformer.PROGRESS_STATE_AVAILABLE) {
                    val p = (holder.progress / 100.0).coerceIn(0.0, 0.99)
                    emitProgress(p, "running", null, null)
                }
                mainHandler.postDelayed(this, 200)
            }
        }
        progressRunnable = runnable
        mainHandler.post(runnable)
    }

    private fun stopProgressPolling() {
        progressRunnable?.let { mainHandler.removeCallbacks(it) }
        progressRunnable = null
    }

    private fun acquireExportWakeLock() {
        runCatching {
            releaseExportWakeLock()
            val pm = context.getSystemService(Context.POWER_SERVICE) as? PowerManager
            exportWakeLock = pm?.newWakeLock(
                PowerManager.PARTIAL_WAKE_LOCK,
                "cutcraft:export_wakelock"
            )?.apply {
                setReferenceCounted(false)
                acquire(60 * 60 * 1000L)
            }
        }
    }

    private fun releaseExportWakeLock() {
        runCatching {
            if (exportWakeLock?.isHeld == true) {
                exportWakeLock?.release()
            }
            exportWakeLock = null
        }
    }

    private fun cancelActiveExport() {
        stopProgressPolling()
        releaseExportWakeLock()
        activeTransformer?.cancel()
        activeTransformer = null
    }

    private fun emitProgress(progress: Double, status: String, outputPath: String?, error: String?) {
        mainHandler.post {
            progressSink?.success(
                mapOf(
                    "progress" to progress,
                    "status" to status,
                    "outputPath" to outputPath,
                    "errorMessage" to error,
                )
            )
        }
    }

    private fun folderSize(dir: File?): Long {
        if (dir == null || !dir.exists()) return 0L
        var sum = 0L
        dir.listFiles()?.forEach { child ->
            sum += if (child.isDirectory) folderSize(child) else child.length()
        }
        return sum
    }

    private fun clearDirContents(dir: File?) {
        if (dir == null || !dir.exists()) return
        dir.listFiles()?.forEach { child ->
            runCatching {
                if (child.isDirectory) {
                    clearDirContents(child)
                    child.delete()
                } else {
                    child.delete()
                }
            }
        }
    }

    private fun saveVideoToGallery(sourcePath: String): String {
        val srcFile = File(sourcePath)
        if (!srcFile.exists()) return "ERROR:File not found"
        val displayName = srcFile.name.ifBlank { "VDP_${System.currentTimeMillis()}.mp4" }

        return try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                val resolver = context.contentResolver
                val values = ContentValues().apply {
                    put(MediaStore.Video.Media.DISPLAY_NAME, displayName)
                    put(MediaStore.Video.Media.MIME_TYPE, "video/mp4")
                    put(
                        MediaStore.Video.Media.RELATIVE_PATH,
                        "${Environment.DIRECTORY_MOVIES}/VideoEditsPro"
                    )
                    put(MediaStore.Video.Media.IS_PENDING, 1)
                }
                val uri = resolver.insert(MediaStore.Video.Media.EXTERNAL_CONTENT_URI, values)
                    ?: return "ERROR:Could not create gallery entry"

                resolver.openOutputStream(uri)?.use { out ->
                    srcFile.inputStream().use { input -> input.copyTo(out) }
                } ?: return "ERROR:Could not write to gallery"

                values.clear()
                values.put(MediaStore.Video.Media.IS_PENDING, 0)
                resolver.update(uri, values, null, null)
                "Movies/VideoEditsPro/$displayName"
            } else {
                @Suppress("DEPRECATION")
                val moviesDir = File(
                    Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_MOVIES),
                    "VideoEditsPro"
                )
                if (!moviesDir.exists()) moviesDir.mkdirs()
                val dest = File(moviesDir, displayName)
                srcFile.copyTo(dest, overwrite = true)
                MediaScannerConnection.scanFile(
                    context,
                    arrayOf(dest.absolutePath),
                    arrayOf("video/mp4"),
                    null
                )
                "Movies/VideoEditsPro/$displayName"
            }
        } catch (e: Exception) {
            "ERROR:${e.message ?: "Gallery save failed"}"
        }
    }
}
