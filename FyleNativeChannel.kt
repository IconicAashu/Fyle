package com.iconicaashu.fyle

import android.Manifest
import android.app.Activity
import android.app.KeyguardManager
import android.content.ActivityNotFoundException
import android.content.Context
import android.content.Intent
import android.content.pm.ApplicationInfo
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.graphics.drawable.BitmapDrawable
import android.graphics.drawable.Drawable
import android.hardware.biometrics.BiometricManager
import android.hardware.biometrics.BiometricPrompt
import android.media.AudioAttributes
import android.media.MediaMetadataRetriever
import android.media.MediaPlayer
import android.media.MediaScannerConnection
import android.media.PlaybackParams
import android.net.ConnectivityManager
import android.net.NetworkCapabilities
import android.net.Uri
import android.os.Build
import android.os.CancellationSignal
import android.os.Environment
import android.os.Handler
import android.os.Looper
import android.os.StatFs
import android.provider.MediaStore
import android.provider.Settings
import android.view.Surface
import android.webkit.MimeTypeMap
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import androidx.core.content.FileProvider
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.view.TextureRegistry
import java.io.BufferedInputStream
import java.io.BufferedOutputStream
import java.io.ByteArrayOutputStream
import java.io.File
import java.io.FileInputStream
import java.io.FileOutputStream
import java.net.Inet4Address
import java.net.NetworkInterface
import java.util.Locale
import java.util.concurrent.Executors
import java.util.zip.ZipEntry
import java.util.zip.ZipFile
import java.util.zip.ZipInputStream
import java.util.zip.ZipOutputStream

class FyleNativeChannel(
    private val activity: Activity,
    messenger: BinaryMessenger,
    private val textureRegistry: TextureRegistry
) : MethodChannel.MethodCallHandler {

    private val channel = MethodChannel(messenger, CHANNEL_NAME)
    private val mainHandler = Handler(Looper.getMainLooper())
    private val ioExecutor = Executors.newFixedThreadPool(4)
    private val thumbExecutor = Executors.newFixedThreadPool(4)
    private val zipExecutor = Executors.newSingleThreadExecutor()

    private var pendingPermissionResult: MethodChannel.Result? = null
    private var pendingBiometricResult: MethodChannel.Result? = null

    // Built-in Video Player (MediaPlayer + Flutter TextureRegistry)
    private var videoPlayer: MediaPlayer? = null
    private var videoTextureEntry: TextureRegistry.SurfaceTextureEntry? = null
    private var videoSurface: Surface? = null
    private var videoPrepared = false
    private var videoMuted = false
    private var videoSpeed = 1.0f
    private var videoWidth = 0
    private var videoHeight = 0

    private val videoTickRunnable = object : Runnable {
        override fun run() {
            val mp = videoPlayer ?: return
            if (videoPrepared) {
                emitVideoState(
                    if (mp.isPlaying) "playing" else "paused",
                    completed = false
                )
            }
            if (videoPlayer != null && videoPrepared && mp.isPlaying) {
                mainHandler.postDelayed(this, 220L)
            }
        }
    }

    // Built-in Audio Player (MediaPlayer + MediaMetadataRetriever)
    private var audioPlayer: MediaPlayer? = null
    private var audioPrepared = false
    private var audioLooping = false

    private val audioTickRunnable = object : Runnable {
        override fun run() {
            val mp = audioPlayer ?: return
            if (audioPrepared) {
                emitAudioState(
                    if (mp.isPlaying) "playing" else "paused",
                    completed = false
                )
            }
            if (audioPlayer != null && audioPrepared && mp.isPlaying) {
                mainHandler.postDelayed(this, 200L)
            }
        }
    }

    init {
        channel.setMethodCallHandler(this)
        WifiBridgeService.onStopRequested = {
            mainHandler.post {
                channel.invokeMethod("onBridgeStoppedFromNotification", null)
            }
        }
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "hasStoragePermission" -> result.success(hasStoragePermission())
            "requestStoragePermission" -> requestStoragePermission(result)
            "openAppSettings" -> {
                openAppDetailsSettings()
                result.success(true)
            }
            "getEnvironmentPaths" -> result.success(getEnvironmentPaths())
            "getStorageStats" -> runIo(result) { getStorageStats() }
            "getCategorySummaries" -> runIo(result) { getCategorySummaries() }
            "getRecentFiles" -> {
                val limit = call.argument<Int>("limit") ?: 15
                runIo(result) { getRecentFiles(limit) }
            }
            "getFilesByCategory" -> {
                val category = call.argument<String>("category") ?: ""
                val limit = call.argument<Int>("limit") ?: 500
                runIo(result) { getFilesByCategory(category, limit) }
            }
            "searchFilesGlobal" -> {
                val query = call.argument<String>("query") ?: ""
                val showHidden = call.argument<Boolean>("showHidden") ?: false
                val limit = call.argument<Int>("limit") ?: 200
                runIo(result) { searchFilesGlobal(query, showHidden, limit) }
            }
            "getThumbnail" -> {
                val path = call.argument<String>("path") ?: ""
                val kind = call.argument<String>("kind") ?: "image"
                val size = (call.argument<Int>("size") ?: 256).coerceIn(64, 512)
                runThumb(result) { generateThumbnail(path, kind, size) }
            }
            "openFile" -> {
                val path = call.argument<String>("path") ?: ""
                result.success(openFile(path))
            }
            "shareFiles" -> {
                val paths = call.argument<List<String>>("paths") ?: emptyList()
                result.success(shareFiles(paths))
            }
            "notifyMediaScan" -> {
                val paths = call.argument<List<String>>("paths") ?: emptyList()
                notifyMediaScan(paths)
                result.success(true)
            }
            // Phase 2: Wi-Fi PC Bridge
            "getWifiIpAddress" -> result.success(getWifiIpAddress())
            "startBridgeService" -> {
                val url = call.argument<String>("url") ?: ""
                startBridgeService(url)
                result.success(true)
            }
            "stopBridgeService" -> {
                stopBridgeService()
                result.success(true)
            }
            // Phase 2: Native ZIP Archive Manager
            "listZipEntries" -> {
                val zipPath = call.argument<String>("zipPath") ?: ""
                runIo(result) { listZipEntries(zipPath) }
            }
            "zipEntries" -> {
                val sourcePaths = call.argument<List<String>>("sourcePaths") ?: emptyList()
                val destZipPath = call.argument<String>("destZipPath") ?: ""
                runZip(result) { zipEntries(sourcePaths, destZipPath) }
            }
            "unzipArchive" -> {
                val zipPath = call.argument<String>("zipPath") ?: ""
                val destDir = call.argument<String>("destDir") ?: ""
                runZip(result) { unzipArchive(zipPath, destDir) }
            }
            // Phase 3: Biometric / Device Credential Auth & External Intents
            "canAuthenticateBiometric" -> result.success(canAuthenticateBiometric())
            "authenticateBiometric" -> {
                val reason = call.argument<String>("reason") ?: "Unlock Private Vault"
                authenticateBiometric(reason, result)
            }
            "openUrl" -> {
                val url = call.argument<String>("url") ?: ""
                result.success(openUrl(url))
            }
            "installApk" -> {
                val path = call.argument<String>("path") ?: ""
                result.success(installApk(path))
            }
            // APK Extractor (native PackageManager)
            "listInstalledApps" -> {
                val includeSystem = call.argument<Boolean>("includeSystem") ?: false
                runIo(result) { listInstalledApps(includeSystem) }
            }
            "getAppIcon" -> {
                val pkg = call.argument<String>("packageName") ?: ""
                val size = (call.argument<Int>("size") ?: 128).coerceIn(48, 256)
                runThumb(result) { getAppIcon(pkg, size) }
            }
            "extractApk" -> {
                val sourcePath = call.argument<String>("sourcePath") ?: ""
                val fileName = call.argument<String>("fileName") ?: "app.apk"
                runIo(result) { extractApk(sourcePath, fileName) }
            }
            // Built-in Video Player (MediaPlayer + SurfaceTexture)
            "videoOpen" -> {
                val path = call.argument<String>("path") ?: ""
                result.success(videoOpen(path))
            }
            "videoPlay" -> {
                videoPlay()
                result.success(true)
            }
            "videoPause" -> {
                videoPause()
                result.success(true)
            }
            "videoSeek" -> {
                val posMs = call.argument<Int>("positionMs") ?: 0
                videoSeek(posMs)
                result.success(true)
            }
            "videoSetSpeed" -> {
                val speed = (call.argument<Double>("speed") ?: 1.0).toFloat()
                videoSetSpeed(speed)
                result.success(true)
            }
            "videoSetMute" -> {
                val muted = call.argument<Boolean>("muted") ?: false
                videoSetMute(muted)
                result.success(true)
            }
            "videoDispose" -> {
                releaseVideoPlayer()
                result.success(true)
            }
            // Built-in Audio Player (MediaPlayer + MediaMetadataRetriever)
            "audioGetMetadata" -> {
                val path = call.argument<String>("path") ?: ""
                runThumb(result) { audioGetMetadata(path) }
            }
            "audioOpen" -> {
                val path = call.argument<String>("path") ?: ""
                result.success(audioOpen(path))
            }
            "audioPlay" -> {
                audioPlay()
                result.success(true)
            }
            "audioPause" -> {
                audioPause()
                result.success(true)
            }
            "audioSeek" -> {
                val posMs = call.argument<Int>("positionMs") ?: 0
                audioSeek(posMs)
                result.success(true)
            }
            "audioSetLooping" -> {
                val loop = call.argument<Boolean>("looping") ?: false
                audioSetLooping(loop)
                result.success(true)
            }
            "audioDispose" -> {
                releaseAudioPlayer()
                result.success(true)
            }
            else -> result.notImplemented()
        }
    }

    private fun <T> runIo(result: MethodChannel.Result, block: () -> T) {
        ioExecutor.execute {
            try {
                val value = block()
                mainHandler.post { result.success(value) }
            } catch (e: Exception) {
                mainHandler.post { result.error("IO_ERROR", e.message, null) }
            }
        }
    }

    private fun <T> runZip(result: MethodChannel.Result, block: () -> T) {
        zipExecutor.execute {
            try {
                val value = block()
                mainHandler.post { result.success(value) }
            } catch (e: Exception) {
                mainHandler.post { result.error("ZIP_ERROR", e.message, null) }
            }
        }
    }

    private fun <T> runThumb(result: MethodChannel.Result, block: () -> T) {
        thumbExecutor.execute {
            try {
                val value = block()
                mainHandler.post { result.success(value) }
            } catch (_: Exception) {
                mainHandler.post { result.success(null) }
            }
        }
    }

    private fun emitZipProgress(
        operation: String,
        currentName: String,
        processed: Int,
        total: Int,
        bytesProcessed: Long,
        totalBytes: Long
    ) {
        mainHandler.post {
            channel.invokeMethod(
                "onZipProgress",
                mapOf(
                    "operation" to operation,
                    "currentName" to currentName,
                    "processed" to processed,
                    "total" to total,
                    "bytesProcessed" to bytesProcessed,
                    "totalBytes" to totalBytes
                )
            )
        }
    }

    private fun canAuthenticateBiometric(): Boolean {
        val km = activity.getSystemService(Context.KEYGUARD_SERVICE) as? KeyguardManager
        val hasDeviceLock = km?.isDeviceSecure == true
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            val bm = activity.getSystemService(BiometricManager::class.java) ?: return hasDeviceLock
            val canAuth = bm.canAuthenticate(
                BiometricManager.Authenticators.BIOMETRIC_STRONG or
                    BiometricManager.Authenticators.BIOMETRIC_WEAK or
                    BiometricManager.Authenticators.DEVICE_CREDENTIAL
            ) == BiometricManager.BIOMETRIC_SUCCESS
            return canAuth || hasDeviceLock
        }
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            hasDeviceLock || activity.packageManager.hasSystemFeature(PackageManager.FEATURE_FINGERPRINT)
        } else {
            hasDeviceLock
        }
    }

    private fun authenticateBiometric(reason: String, result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            try {
                val cancellation = CancellationSignal()
                val builder = BiometricPrompt.Builder(activity)
                    .setTitle("Fyle Private Vault")
                    .setDescription(reason)

                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                    builder.setAllowedAuthenticators(
                        BiometricManager.Authenticators.BIOMETRIC_STRONG or
                            BiometricManager.Authenticators.BIOMETRIC_WEAK or
                            BiometricManager.Authenticators.DEVICE_CREDENTIAL
                    )
                } else {
                    builder.setNegativeButton("Use PIN", activity.mainExecutor) { _, _ ->
                        mainHandler.post { result.success(false) }
                    }
                }

                val prompt = builder.build()
                prompt.authenticate(
                    cancellation,
                    activity.mainExecutor,
                    object : BiometricPrompt.AuthenticationCallback() {
                        override fun onAuthenticationSucceeded(authResult: BiometricPrompt.AuthenticationResult?) {
                            mainHandler.post { result.success(true) }
                        }

                        override fun onAuthenticationError(errorCode: Int, errString: CharSequence?) {
                            mainHandler.post { result.success(false) }
                        }

                        override fun onAuthenticationFailed() {
                            // Keep prompt visible for retry.
                        }
                    }
                )
                return
            } catch (_: Exception) {
                // Fall through to KeyguardManager credential prompt.
            }
        }

        val km = activity.getSystemService(Context.KEYGUARD_SERVICE) as? KeyguardManager
        @Suppress("DEPRECATION")
        val intent = km?.createConfirmDeviceCredentialIntent("Fyle Private Vault", reason)
        if (intent != null) {
            pendingBiometricResult = result
            @Suppress("DEPRECATION")
            activity.startActivityForResult(intent, REQUEST_CODE_KEYGUARD)
        } else {
            result.success(false)
        }
    }

    private fun openUrl(url: String): Boolean {
        if (url.isBlank()) return false
        return try {
            val intent = Intent(Intent.ACTION_VIEW, Uri.parse(url)).apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            activity.startActivity(intent)
            true
        } catch (_: Exception) {
            false
        }
    }

    private fun installApk(path: String): Boolean {
        val file = File(path)
        if (!file.exists() || !file.isFile) return false
        return try {
            val uri = getFileUri(activity, file)
            val intent = Intent(Intent.ACTION_VIEW).apply {
                setDataAndType(uri, "application/vnd.android.package-archive")
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            activity.startActivity(intent)
            true
        } catch (_: Exception) {
            false
        }
    }

    private fun getWifiIpAddress(): String? {
        try {
            val cm = activity.getSystemService(Context.CONNECTIVITY_SERVICE) as? ConnectivityManager
            if (cm != null) {
                val activeNetwork = cm.activeNetwork
                val caps = cm.getNetworkCapabilities(activeNetwork)
                if (caps != null && caps.hasTransport(NetworkCapabilities.TRANSPORT_WIFI)) {
                    val linkProps = cm.getLinkProperties(activeNetwork)
                    val wifiAddr = linkProps?.linkAddresses
                        ?.map { it.address }
                        ?.firstOrNull { it is Inet4Address && !it.isLoopbackAddress }
                        ?.hostAddress
                    if (!wifiAddr.isNullOrBlank()) return wifiAddr
                }
            }
        } catch (_: Exception) {
        }

        return try {
            val interfaces = NetworkInterface.getNetworkInterfaces()?.toList().orEmpty()
            val candidates = mutableListOf<Pair<String, String>>()
            for (iface in interfaces) {
                if (!iface.isUp || iface.isLoopback) continue
                for (addr in iface.inetAddresses) {
                    if (addr is Inet4Address && !addr.isLoopbackAddress && addr.isSiteLocalAddress) {
                        val ip = addr.hostAddress ?: continue
                        candidates.add(iface.name.lowercase(Locale.ROOT) to ip)
                    }
                }
            }
            candidates.firstOrNull { it.first.startsWith("wlan") }?.second
                ?: candidates.firstOrNull { it.first.startsWith("ap") }?.second
                ?: candidates.firstOrNull()?.second
        } catch (_: Exception) {
            null
        }
    }

    private fun startBridgeService(url: String) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            val granted = ContextCompat.checkSelfPermission(
                activity,
                Manifest.permission.POST_NOTIFICATIONS
            ) == PackageManager.PERMISSION_GRANTED
            if (!granted) {
                ActivityCompat.requestPermissions(
                    activity,
                    arrayOf(Manifest.permission.POST_NOTIFICATIONS),
                    REQUEST_CODE_NOTIFICATIONS
                )
            }
        }

        val intent = Intent(activity, WifiBridgeService::class.java).apply {
            action = WifiBridgeService.ACTION_START
            putExtra(WifiBridgeService.EXTRA_URL, url)
        }
        try {
            ContextCompat.startForegroundService(activity, intent)
        } catch (_: Exception) {
        }
    }

    private fun stopBridgeService() {
        val intent = Intent(activity, WifiBridgeService::class.java)
        try {
            activity.stopService(intent)
        } catch (_: Exception) {
        }
    }

    private fun listZipEntries(zipPath: String): List<Map<String, Any>> {
        val file = File(zipPath)
        if (!file.exists() || !file.isFile) {
            throw IllegalArgumentException("Archive not found")
        }
        val entries = mutableListOf<Map<String, Any>>()
        ZipFile(file).use { zip ->
            val enumEntries = zip.entries()
            while (enumEntries.hasMoreElements()) {
                val entry = enumEntries.nextElement()
                entries.add(
                    mapOf(
                        "name" to entry.name,
                        "sizeBytes" to entry.size.coerceAtLeast(0L),
                        "compressedBytes" to entry.compressedSize.coerceAtLeast(0L),
                        "isDirectory" to entry.isDirectory,
                        "modifiedMs" to entry.time.coerceAtLeast(0L)
                    )
                )
            }
        }
        return entries
    }

    private fun zipEntries(sourcePaths: List<String>, destZipPath: String): Map<String, Any> {
        if (sourcePaths.isEmpty()) {
            throw IllegalArgumentException("No files selected to compress")
        }
        val sources = sourcePaths.map { File(it) }.filter { it.exists() }
        if (sources.isEmpty()) {
            throw IllegalArgumentException("Selected files no longer exist")
        }

        val fileItems = mutableListOf<Pair<File, String>>()
        var totalBytes = 0L

        for (src in sources) {
            if (src.isDirectory) {
                collectDirectoryFiles(src, src.name, fileItems)
            } else {
                fileItems.add(src to src.name)
            }
        }
        for ((f, _) in fileItems) {
            if (f.isFile) totalBytes += f.length()
        }

        val destFile = File(destZipPath)
        destFile.parentFile?.mkdirs()

        val buffer = ByteArray(64 * 1024)
        var processedCount = 0
        var bytesProcessed = 0L

        ZipOutputStream(BufferedOutputStream(FileOutputStream(destFile), 64 * 1024)).use { zos ->
            zos.setLevel(6)
            for ((file, entryName) in fileItems) {
                processedCount++
                if (file.isDirectory) {
                    val dirName = if (entryName.endsWith("/")) entryName else "$entryName/"
                    zos.putNextEntry(ZipEntry(dirName))
                    zos.closeEntry()
                    emitZipProgress("zip", file.name, processedCount, fileItems.size, bytesProcessed, totalBytes)
                } else {
                    val entry = ZipEntry(entryName.replace('\\', '/')).apply {
                        time = file.lastModified()
                    }
                    zos.putNextEntry(entry)
                    BufferedInputStream(FileInputStream(file), 64 * 1024).use { bis ->
                        var read: Int
                        while (bis.read(buffer).also { read = it } != -1) {
                            zos.write(buffer, 0, read)
                            bytesProcessed += read
                        }
                    }
                    zos.closeEntry()
                    emitZipProgress("zip", file.name, processedCount, fileItems.size, bytesProcessed, totalBytes)
                }
            }
        }

        notifyMediaScan(listOf(destFile.absolutePath))
        return mapOf(
            "path" to destFile.absolutePath,
            "entryCount" to fileItems.size,
            "sizeBytes" to destFile.length()
        )
    }

    private fun collectDirectoryFiles(
        dir: File,
        prefix: String,
        out: MutableList<Pair<File, String>>
    ) {
        val children = dir.listFiles()
        if (children == null || children.isEmpty()) {
            out.add(dir to "$prefix/")
            return
        }
        for (child in children) {
            val childEntry = "$prefix/${child.name}"
            if (child.isDirectory) {
                collectDirectoryFiles(child, childEntry, out)
            } else if (child.isFile) {
                out.add(child to childEntry)
            }
        }
    }

    private fun unzipArchive(zipPath: String, destDirPath: String): Map<String, Any> {
        val zipFile = File(zipPath)
        if (!zipFile.exists() || !zipFile.isFile) {
            throw IllegalArgumentException("Archive not found")
        }
        val destDir = File(destDirPath)
        if (!destDir.exists()) destDir.mkdirs()
        val canonicalDest = destDir.canonicalPath

        var totalEntries = 0
        var totalBytes = 0L
        ZipFile(zipFile).use { zf ->
            val en = zf.entries()
            while (en.hasMoreElements()) {
                val e = en.nextElement()
                totalEntries++
                if (!e.isDirectory && e.size > 0) totalBytes += e.size
            }
        }

        val buffer = ByteArray(64 * 1024)
        val extractedPaths = mutableListOf<String>()
        var processed = 0
        var bytesProcessed = 0L

        ZipInputStream(BufferedInputStream(FileInputStream(zipFile), 64 * 1024)).use { zis ->
            var entry: ZipEntry? = zis.nextEntry
            while (entry != null) {
                processed++
                val target = File(destDir, entry.name)
                val canonicalTarget = target.canonicalPath

                if (canonicalTarget != canonicalDest &&
                    !canonicalTarget.startsWith(canonicalDest + File.separator)
                ) {
                    throw SecurityException("Blocked unsafe archive entry: ${entry.name}")
                }

                if (entry.isDirectory) {
                    target.mkdirs()
                } else {
                    target.parentFile?.mkdirs()
                    BufferedOutputStream(FileOutputStream(target), 64 * 1024).use { bos ->
                        var read: Int
                        while (zis.read(buffer).also { read = it } != -1) {
                            bos.write(buffer, 0, read)
                            bytesProcessed += read
                        }
                    }
                    extractedPaths.add(target.absolutePath)
                }
                zis.closeEntry()
                emitZipProgress(
                    "unzip",
                    target.name,
                    processed,
                    totalEntries.coerceAtLeast(processed),
                    bytesProcessed,
                    totalBytes
                )
                entry = zis.nextEntry
            }
        }

        if (extractedPaths.isNotEmpty()) {
            notifyMediaScan(extractedPaths.take(50))
        }
        return mapOf(
            "destDir" to destDir.absolutePath,
            "extractedCount" to extractedPaths.size
        )
    }

    private fun hasStoragePermission(): Boolean {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            Environment.isExternalStorageManager()
        } else {
            val read = ContextCompat.checkSelfPermission(
                activity,
                Manifest.permission.READ_EXTERNAL_STORAGE
            ) == PackageManager.PERMISSION_GRANTED
            val write = ContextCompat.checkSelfPermission(
                activity,
                Manifest.permission.WRITE_EXTERNAL_STORAGE
            ) == PackageManager.PERMISSION_GRANTED
            read && write
        }
    }

    private fun requestStoragePermission(result: MethodChannel.Result) {
        if (hasStoragePermission()) {
            result.success(true)
            return
        }

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            try {
                val intent = Intent(Settings.ACTION_MANAGE_APP_ALL_FILES_ACCESS_PERMISSION).apply {
                    data = Uri.parse("package:${activity.packageName}")
                    addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                }
                activity.startActivity(intent)
                result.success(false)
            } catch (_: Exception) {
                try {
                    val fallback = Intent(Settings.ACTION_MANAGE_ALL_FILES_ACCESS_PERMISSION).apply {
                        addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                    }
                    activity.startActivity(fallback)
                    result.success(false)
                } catch (_: Exception) {
                    openAppDetailsSettings()
                    result.success(false)
                }
            }
        } else {
            pendingPermissionResult = result
            ActivityCompat.requestPermissions(
                activity,
                arrayOf(
                    Manifest.permission.READ_EXTERNAL_STORAGE,
                    Manifest.permission.WRITE_EXTERNAL_STORAGE
                ),
                REQUEST_CODE_STORAGE
            )
        }
    }

    fun onRequestPermissionsResult(requestCode: Int, grantResults: IntArray) {
        if (requestCode == REQUEST_CODE_STORAGE) {
            val granted = grantResults.isNotEmpty() &&
                grantResults.all { it == PackageManager.PERMISSION_GRANTED }
            pendingPermissionResult?.success(granted)
            pendingPermissionResult = null
        }
    }

    fun onActivityResult(requestCode: Int, resultCode: Int) {
        if (requestCode == REQUEST_CODE_KEYGUARD) {
            pendingBiometricResult?.success(resultCode == Activity.RESULT_OK)
            pendingBiometricResult = null
        }
    }

    private fun openAppDetailsSettings() {
        val intent = Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS).apply {
            data = Uri.parse("package:${activity.packageName}")
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        }
        try {
            activity.startActivity(intent)
        } catch (_: Exception) {
        }
    }

    private fun getEnvironmentPaths(): Map<String, Any> {
        val root = Environment.getExternalStorageDirectory().absolutePath
        return mapOf(
            "rootPath" to root,
            "filesDir" to activity.filesDir.absolutePath,
            "cacheDir" to activity.cacheDir.absolutePath,
            "sdkInt" to Build.VERSION.SDK_INT
        )
    }

    private fun getStorageStats(): Map<String, Long> {
        val path = Environment.getExternalStorageDirectory().path
        val statFs = StatFs(path)
        val total = statFs.totalBytes
        val free = statFs.availableBytes
        val used = (total - free).coerceAtLeast(0L)
        return mapOf(
            "totalBytes" to total,
            "freeBytes" to free,
            "usedBytes" to used
        )
    }

    private fun getCategorySummaries(): Map<String, Map<String, Any>> {
        val counts = mutableMapOf(
            "images" to 0,
            "videos" to 0,
            "audio" to 0,
            "documents" to 0,
            "apks" to 0,
            "archives" to 0
        )
        val sizes = mutableMapOf(
            "images" to 0L,
            "videos" to 0L,
            "audio" to 0L,
            "documents" to 0L,
            "apks" to 0L,
            "archives" to 0L
        )

        val uri = MediaStore.Files.getContentUri("external")
        val projection = arrayOf(
            MediaStore.Files.FileColumns.DATA,
            MediaStore.Files.FileColumns.SIZE,
            MediaStore.Files.FileColumns.MIME_TYPE,
            MediaStore.Files.FileColumns.MEDIA_TYPE
        )

        activity.contentResolver.query(uri, projection, null, null, null)?.use { cursor ->
            val dataIdx = cursor.getColumnIndexOrThrow(MediaStore.Files.FileColumns.DATA)
            val sizeIdx = cursor.getColumnIndexOrThrow(MediaStore.Files.FileColumns.SIZE)
            val mimeIdx = cursor.getColumnIndexOrThrow(MediaStore.Files.FileColumns.MIME_TYPE)
            val typeIdx = cursor.getColumnIndexOrThrow(MediaStore.Files.FileColumns.MEDIA_TYPE)

            while (cursor.moveToNext()) {
                val path = cursor.getString(dataIdx) ?: continue
                if (isHiddenOrTrash(path)) continue
                val size = cursor.getLong(sizeIdx).coerceAtLeast(0L)
                val mime = cursor.getString(mimeIdx) ?: ""
                val mediaType = cursor.getInt(typeIdx)

                val category = classifyFile(path, mime, mediaType) ?: continue
                counts[category] = (counts[category] ?: 0) + 1
                sizes[category] = (sizes[category] ?: 0L) + size
            }
        }

        val result = mutableMapOf<String, Map<String, Any>>()
        for (key in counts.keys) {
            result[key] = mapOf(
                "count" to (counts[key] ?: 0),
                "totalBytes" to (sizes[key] ?: 0L)
            )
        }
        return result
    }

    private fun getRecentFiles(limit: Int): List<Map<String, Any>> {
        val uri = MediaStore.Files.getContentUri("external")
        val projection = arrayOf(
            MediaStore.Files.FileColumns.DATA,
            MediaStore.Files.FileColumns.DISPLAY_NAME,
            MediaStore.Files.FileColumns.SIZE,
            MediaStore.Files.FileColumns.DATE_MODIFIED,
            MediaStore.Files.FileColumns.MIME_TYPE,
            MediaStore.Files.FileColumns.MEDIA_TYPE
        )
        val selection = "${MediaStore.Files.FileColumns.SIZE} > 0"
        val sortOrder = "${MediaStore.Files.FileColumns.DATE_MODIFIED} DESC"
        val results = mutableListOf<Map<String, Any>>()

        activity.contentResolver.query(uri, projection, selection, null, sortOrder)?.use { cursor ->
            val dataIdx = cursor.getColumnIndexOrThrow(MediaStore.Files.FileColumns.DATA)
            val nameIdx = cursor.getColumnIndexOrThrow(MediaStore.Files.FileColumns.DISPLAY_NAME)
            val sizeIdx = cursor.getColumnIndexOrThrow(MediaStore.Files.FileColumns.SIZE)
            val modIdx = cursor.getColumnIndexOrThrow(MediaStore.Files.FileColumns.DATE_MODIFIED)
            val mimeIdx = cursor.getColumnIndexOrThrow(MediaStore.Files.FileColumns.MIME_TYPE)

            while (cursor.moveToNext() && results.size < limit) {
                val path = cursor.getString(dataIdx) ?: continue
                if (isHiddenOrTrash(path)) continue
                val file = File(path)
                if (!file.exists() || !file.isFile) continue
                val name = cursor.getString(nameIdx)?.takeIf { it.isNotEmpty() } ?: file.name
                val size = cursor.getLong(sizeIdx).takeIf { it > 0 } ?: file.length()
                val modMs = cursor.getLong(modIdx) * 1000L
                val mime = cursor.getString(mimeIdx) ?: detectMimeType(path)

                results.add(
                    mapOf(
                        "path" to path,
                        "name" to name,
                        "sizeBytes" to size,
                        "modifiedMs" to if (modMs > 0) modMs else file.lastModified(),
                        "isDirectory" to false,
                        "mimeType" to mime
                    )
                )
            }
        }
        return results
    }

    private fun getFilesByCategory(category: String, limit: Int): List<Map<String, Any>> {
        val uri = MediaStore.Files.getContentUri("external")
        val projection = arrayOf(
            MediaStore.Files.FileColumns.DATA,
            MediaStore.Files.FileColumns.DISPLAY_NAME,
            MediaStore.Files.FileColumns.SIZE,
            MediaStore.Files.FileColumns.DATE_MODIFIED,
            MediaStore.Files.FileColumns.MIME_TYPE,
            MediaStore.Files.FileColumns.MEDIA_TYPE
        )
        val sortOrder = "${MediaStore.Files.FileColumns.DATE_MODIFIED} DESC"
        val results = mutableListOf<Map<String, Any>>()

        activity.contentResolver.query(uri, projection, null, null, sortOrder)?.use { cursor ->
            val dataIdx = cursor.getColumnIndexOrThrow(MediaStore.Files.FileColumns.DATA)
            val nameIdx = cursor.getColumnIndexOrThrow(MediaStore.Files.FileColumns.DISPLAY_NAME)
            val sizeIdx = cursor.getColumnIndexOrThrow(MediaStore.Files.FileColumns.SIZE)
            val modIdx = cursor.getColumnIndexOrThrow(MediaStore.Files.FileColumns.DATE_MODIFIED)
            val mimeIdx = cursor.getColumnIndexOrThrow(MediaStore.Files.FileColumns.MIME_TYPE)
            val typeIdx = cursor.getColumnIndexOrThrow(MediaStore.Files.FileColumns.MEDIA_TYPE)

            while (cursor.moveToNext() && results.size < limit) {
                val path = cursor.getString(dataIdx) ?: continue
                if (isHiddenOrTrash(path)) continue
                val mime = cursor.getString(mimeIdx) ?: ""
                val mediaType = cursor.getInt(typeIdx)
                if (classifyFile(path, mime, mediaType) != category) continue

                val file = File(path)
                if (!file.exists() || !file.isFile) continue
                val name = cursor.getString(nameIdx)?.takeIf { it.isNotEmpty() } ?: file.name
                val size = cursor.getLong(sizeIdx).takeIf { it >= 0 } ?: file.length()
                val modMs = cursor.getLong(modIdx) * 1000L

                results.add(
                    mapOf(
                        "path" to path,
                        "name" to name,
                        "sizeBytes" to size,
                        "modifiedMs" to if (modMs > 0) modMs else file.lastModified(),
                        "isDirectory" to false,
                        "mimeType" to mime.ifEmpty { detectMimeType(path) }
                    )
                )
            }
        }
        return results
    }

    private fun searchFilesGlobal(
        query: String,
        showHidden: Boolean,
        limit: Int
    ): List<Map<String, Any>> {
        val trimmed = query.trim()
        if (trimmed.isEmpty()) return emptyList()

        val uri = MediaStore.Files.getContentUri("external")
        val projection = arrayOf(
            MediaStore.Files.FileColumns.DATA,
            MediaStore.Files.FileColumns.DISPLAY_NAME,
            MediaStore.Files.FileColumns.SIZE,
            MediaStore.Files.FileColumns.DATE_MODIFIED,
            MediaStore.Files.FileColumns.MIME_TYPE
        )
        val selection = "${MediaStore.Files.FileColumns.DISPLAY_NAME} LIKE ?"
        val selectionArgs = arrayOf("%$trimmed%")
        val sortOrder = "${MediaStore.Files.FileColumns.DATE_MODIFIED} DESC"
        val results = mutableListOf<Map<String, Any>>()

        activity.contentResolver.query(uri, projection, selection, selectionArgs, sortOrder)
            ?.use { cursor ->
                val dataIdx = cursor.getColumnIndexOrThrow(MediaStore.Files.FileColumns.DATA)
                val nameIdx = cursor.getColumnIndexOrThrow(MediaStore.Files.FileColumns.DISPLAY_NAME)
                val sizeIdx = cursor.getColumnIndexOrThrow(MediaStore.Files.FileColumns.SIZE)
                val modIdx = cursor.getColumnIndexOrThrow(MediaStore.Files.FileColumns.DATE_MODIFIED)
                val mimeIdx = cursor.getColumnIndexOrThrow(MediaStore.Files.FileColumns.MIME_TYPE)

                while (cursor.moveToNext() && results.size < limit) {
                    val path = cursor.getString(dataIdx) ?: continue
                    if (!showHidden && isHiddenOrTrash(path)) continue
                    val file = File(path)
                    if (!file.exists()) continue
                    val name = cursor.getString(nameIdx)?.takeIf { it.isNotEmpty() } ?: file.name
                    val isDir = file.isDirectory
                    val size = if (isDir) 0L else cursor.getLong(sizeIdx).takeIf { it >= 0 } ?: file.length()
                    val modMs = cursor.getLong(modIdx) * 1000L
                    val mime = if (isDir) "" else (cursor.getString(mimeIdx) ?: detectMimeType(path))

                    results.add(
                        mapOf(
                            "path" to path,
                            "name" to name,
                            "sizeBytes" to size,
                            "modifiedMs" to if (modMs > 0) modMs else file.lastModified(),
                            "isDirectory" to isDir,
                            "mimeType" to mime
                        )
                    )
                }
            }
        return results
    }

    private fun generateThumbnail(path: String, kind: String, size: Int): ByteArray? {
        val file = File(path)
        if (!file.exists() || !file.isFile) return null

        val bitmap = when (kind) {
            "image" -> decodeSampledBitmap(path, size)
            "video" -> extractVideoFrame(path, size)
            "apk" -> extractApkIcon(path, size)
            else -> null
        } ?: return null

        return try {
            val out = ByteArrayOutputStream()
            val ext = path.substringAfterLast('.', "").lowercase(Locale.ROOT)
            val preserveAlpha = kind == "apk" ||
                ext == "png" ||
                ext == "webp" ||
                ext == "gif" ||
                bitmap.hasAlpha()
            val format = if (preserveAlpha) {
                Bitmap.CompressFormat.PNG
            } else if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                Bitmap.CompressFormat.WEBP_LOSSY
            } else {
                Bitmap.CompressFormat.JPEG
            }
            val quality = if (preserveAlpha) 100 else 82
            bitmap.compress(format, quality, out)
            if (!bitmap.isRecycled) {
                bitmap.recycle()
            }
            out.toByteArray()
        } catch (_: Exception) {
            null
        }
    }

    private fun decodeSampledBitmap(path: String, reqSize: Int): Bitmap? {
        val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        BitmapFactory.decodeFile(path, bounds)
        if (bounds.outWidth <= 0 || bounds.outHeight <= 0) return null

        var sample = 1
        while (bounds.outWidth / (sample * 2) >= reqSize &&
            bounds.outHeight / (sample * 2) >= reqSize
        ) {
            sample *= 2
        }

        // Always decode with ARGB_8888 so transparent PNGs/WebPs never render
        // with black lower halves or corrupted alpha channels.
        val opts = BitmapFactory.Options().apply {
            inSampleSize = sample
            inPreferredConfig = Bitmap.Config.ARGB_8888
            inScaled = false
        }
        val decoded = BitmapFactory.decodeFile(path, opts) ?: return null
        val maxDim = maxOf(decoded.width, decoded.height)
        if (maxDim > reqSize * 2) {
            val scale = (reqSize * 2).toFloat() / maxDim.toFloat()
            val targetW = (decoded.width * scale).toInt().coerceAtLeast(1)
            val targetH = (decoded.height * scale).toInt().coerceAtLeast(1)
            val scaled = Bitmap.createScaledBitmap(decoded, targetW, targetH, true)
            if (scaled != decoded && !decoded.isRecycled) {
                decoded.recycle()
            }
            return scaled
        }
        return decoded
    }

    private fun extractVideoFrame(path: String, size: Int): Bitmap? {
        val retriever = MediaMetadataRetriever()
        return try {
            retriever.setDataSource(path)
            val raw = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O_MR1) {
                retriever.getScaledFrameAtTime(1_000_000L, MediaMetadataRetriever.OPTION_CLOSEST_SYNC, size, size)
            } else {
                retriever.getFrameAtTime(1_000_000L, MediaMetadataRetriever.OPTION_CLOSEST_SYNC)
            } ?: retriever.frameAtTime
            raw
        } catch (_: Exception) {
            null
        } finally {
            try {
                retriever.release()
            } catch (_: Exception) {
            }
        }
    }

    private fun extractApkIcon(path: String, size: Int): Bitmap? {
        val pm = activity.packageManager
        val info = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            pm.getPackageArchiveInfo(path, PackageManager.PackageInfoFlags.of(0))
        } else {
            @Suppress("DEPRECATION")
            pm.getPackageArchiveInfo(path, 0)
        } ?: return null

        val appInfo = info.applicationInfo ?: return null
        appInfo.sourceDir = path
        appInfo.publicSourceDir = path
        val drawable: Drawable = appInfo.loadIcon(pm)

        if (drawable is BitmapDrawable && drawable.bitmap != null) {
            return Bitmap.createScaledBitmap(drawable.bitmap, size, size, true)
        }
        val bitmap = Bitmap.createBitmap(size, size, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bitmap)
        drawable.setBounds(0, 0, canvas.width, canvas.height)
        drawable.draw(canvas)
        return bitmap
    }

    private fun listInstalledApps(includeSystem: Boolean): List<Map<String, Any>> {
        val pm = activity.packageManager
        val packages = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            pm.getInstalledPackages(PackageManager.PackageInfoFlags.of(0))
        } else {
            @Suppress("DEPRECATION")
            pm.getInstalledPackages(0)
        }

        val results = mutableListOf<Map<String, Any>>()
        for (pkg in packages) {
            val appInfo = pkg.applicationInfo ?: continue
            val isSystem = (appInfo.flags and ApplicationInfo.FLAG_SYSTEM) != 0
            val isUpdatedSystem = (appInfo.flags and ApplicationInfo.FLAG_UPDATED_SYSTEM_APP) != 0
            if (!includeSystem && isSystem && !isUpdatedSystem) continue

            val sourceDir = appInfo.sourceDir ?: continue
            val apkFile = File(sourceDir)
            if (!apkFile.exists() || !apkFile.canRead()) continue

            val label = try {
                pm.getApplicationLabel(appInfo).toString().trim()
            } catch (_: Exception) {
                pkg.packageName
            }.ifEmpty { pkg.packageName }

            val versionName = pkg.versionName?.ifEmpty { "1.0" } ?: "1.0"
            val versionCode = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                pkg.longVersionCode
            } else {
                @Suppress("DEPRECATION")
                pkg.versionCode.toLong()
            }

            results.add(
                mapOf(
                    "packageName" to pkg.packageName,
                    "appName" to label,
                    "versionName" to versionName,
                    "versionCode" to versionCode,
                    "sourceDir" to sourceDir,
                    "apkSizeBytes" to apkFile.length(),
                    "isSystemApp" to isSystem
                )
            )
        }

        results.sortBy { (it["appName"] as? String)?.lowercase(Locale.ROOT) ?: "" }
        return results
    }

    private fun getAppIcon(packageName: String, size: Int): ByteArray? {
        if (packageName.isBlank()) return null
        return try {
            val pm = activity.packageManager
            val drawable = pm.getApplicationIcon(packageName)
            val bitmap = Bitmap.createBitmap(size, size, Bitmap.Config.ARGB_8888)
            val canvas = Canvas(bitmap)
            drawable.setBounds(0, 0, canvas.width, canvas.height)
            drawable.draw(canvas)
            val out = ByteArrayOutputStream()
            bitmap.compress(Bitmap.CompressFormat.PNG, 100, out)
            if (!bitmap.isRecycled) bitmap.recycle()
            out.toByteArray()
        } catch (_: Exception) {
            null
        }
    }

    private fun extractApk(sourcePath: String, rawFileName: String): String {
        val srcFile = File(sourcePath)
        if (!srcFile.exists() || !srcFile.isFile) {
            throw IllegalArgumentException("Source APK not accessible")
        }

        val downloadsDir = Environment.getExternalStoragePublicDirectory(
            Environment.DIRECTORY_DOWNLOADS
        )
        val outDir = File(downloadsDir, "Fyle APKs")
        if (!outDir.exists()) {
            outDir.mkdirs()
        }

        val safeName = rawFileName
            .replace(Regex("[\\\\/:*?\"<>|]"), "_")
            .trim()
            .ifEmpty { "extracted.apk" }
        val finalName = if (safeName.lowercase(Locale.ROOT).endsWith(".apk")) {
            safeName
        } else {
            "$safeName.apk"
        }

        var destFile = File(outDir, finalName)
        if (destFile.exists()) {
            val stem = finalName.substringBeforeLast('.')
            var counter = 1
            while (destFile.exists() && counter < 500) {
                destFile = File(outDir, "$stem ($counter).apk")
                counter++
            }
        }

        BufferedInputStream(FileInputStream(srcFile), 64 * 1024).use { input ->
            BufferedOutputStream(FileOutputStream(destFile), 64 * 1024).use { output ->
                input.copyTo(output, bufferSize = 64 * 1024)
            }
        }

        notifyMediaScan(listOf(destFile.absolutePath))
        return destFile.absolutePath
    }

    private fun openFile(path: String): Boolean {
        val file = File(path)
        if (!file.exists() || !file.isFile) return false
        return try {
            val uri = getFileUri(activity, file)
            val mime = detectMimeType(path)
            val intent = Intent(Intent.ACTION_VIEW).apply {
                setDataAndType(uri, mime)
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            activity.startActivity(intent)
            true
        } catch (_: ActivityNotFoundException) {
            false
        } catch (_: Exception) {
            false
        }
    }

    private fun shareFiles(paths: List<String>): Boolean {
        val files = paths.map { File(it) }.filter { it.exists() && it.isFile }
        if (files.isEmpty()) return false
        return try {
            val intent = if (files.size == 1) {
                val uri = getFileUri(activity, files.first())
                Intent(Intent.ACTION_SEND).apply {
                    type = detectMimeType(files.first().absolutePath)
                    putExtra(Intent.EXTRA_STREAM, uri)
                    addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                }
            } else {
                val uris = ArrayList<Uri>(files.map { getFileUri(activity, it) })
                Intent(Intent.ACTION_SEND_MULTIPLE).apply {
                    type = "*/*"
                    putParcelableArrayListExtra(Intent.EXTRA_STREAM, uris)
                    addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                }
            }
            val chooser = Intent.createChooser(intent, "Share via")
            chooser.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            activity.startActivity(chooser)
            true
        } catch (_: Exception) {
            false
        }
    }

    private fun notifyMediaScan(paths: List<String>) {
        if (paths.isEmpty()) return
        try {
            MediaScannerConnection.scanFile(
                activity.applicationContext,
                paths.toTypedArray(),
                null,
                null
            )
        } catch (_: Exception) {
        }
    }

    private fun getFileUri(context: Context, file: File): Uri {
        val authority = "${context.packageName}.fileprovider"
        return FileProvider.getUriForFile(context, authority, file)
    }

    private fun detectMimeType(path: String): String {
        val ext = path.substringAfterLast('.', "").lowercase(Locale.ROOT)
        if (ext == "apk") return "application/vnd.android.package-archive"
        if (ext.isEmpty()) return "*/*"
        return MimeTypeMap.getSingleton().getMimeTypeFromExtension(ext) ?: "*/*"
    }

    private fun isHiddenOrTrash(path: String): Boolean {
        return path.contains("/.") ||
            path.contains("/.Trash") ||
            path.contains("/Android/data/") ||
            path.contains("/Android/obb/")
    }

    private fun classifyFile(path: String, mime: String, mediaType: Int): String? {
        val ext = path.substringAfterLast('.', "").lowercase(Locale.ROOT)
        return when {
            ext == "apk" || ext == "apks" || ext == "xapk" ||
                mime == "application/vnd.android.package-archive" -> "apks"

            ext in ARCHIVE_EXTS || mime in ARCHIVE_MIMES -> "archives"

            mediaType == MediaStore.Files.FileColumns.MEDIA_TYPE_IMAGE ||
                mime.startsWith("image/") || ext in IMAGE_EXTS -> "images"

            mediaType == MediaStore.Files.FileColumns.MEDIA_TYPE_VIDEO ||
                mime.startsWith("video/") || ext in VIDEO_EXTS -> "videos"

            mediaType == MediaStore.Files.FileColumns.MEDIA_TYPE_AUDIO ||
                mime.startsWith("audio/") || ext in AUDIO_EXTS -> "audio"

            ext in DOCUMENT_EXTS || mime in DOCUMENT_MIMES ||
                mime.startsWith("text/") -> "documents"

            else -> null
        }
    }

    // --- Built-in Video Player ---
    private fun videoOpen(path: String): Long? {
        releaseVideoPlayer()
        val file = File(path)
        if (!file.exists() || !file.isFile) return null

        return try {
            val entry = textureRegistry.createSurfaceTexture()
            val surface = Surface(entry.surfaceTexture())
            videoTextureEntry = entry
            videoSurface = surface
            videoPrepared = false
            videoWidth = 0
            videoHeight = 0

            val mp = MediaPlayer().apply {
                setAudioAttributes(
                    AudioAttributes.Builder()
                        .setUsage(AudioAttributes.USAGE_MEDIA)
                        .setContentType(AudioAttributes.CONTENT_TYPE_MOVIE)
                        .build()
                )
                setSurface(surface)
                setDataSource(path)
                setOnVideoSizeChangedListener { _, w, h ->
                    this@FyleNativeChannel.videoWidth = w
                    this@FyleNativeChannel.videoHeight = h
                    if (videoPrepared) {
                        emitVideoState(if (isPlaying) "playing" else "paused", false)
                    }
                }
                setOnPreparedListener { player ->
                    videoPrepared = true
                    this@FyleNativeChannel.videoWidth = player.videoWidth
                    this@FyleNativeChannel.videoHeight = player.videoHeight
                    if (videoMuted) player.setVolume(0f, 0f)
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M && videoSpeed != 1.0f) {
                        try {
                            player.playbackParams = player.playbackParams.setSpeed(videoSpeed)
                        } catch (_: Exception) {
                        }
                    }
                    player.start()
                    emitVideoState("playing", false)
                    startVideoTicker()
                }
                setOnCompletionListener {
                    mainHandler.removeCallbacks(videoTickRunnable)
                    emitVideoState("completed", true)
                }
                setOnInfoListener { _, what, _ ->
                    when (what) {
                        MediaPlayer.MEDIA_INFO_BUFFERING_START -> {
                            emitVideoState("buffering", false, buffering = true)
                            true
                        }
                        MediaPlayer.MEDIA_INFO_BUFFERING_END -> {
                            emitVideoState(
                                if (isPlaying) "playing" else "paused",
                                false,
                                buffering = false
                            )
                            true
                        }
                        else -> false
                    }
                }
                setOnErrorListener { _, _, _ ->
                    mainHandler.removeCallbacks(videoTickRunnable)
                    emitVideoState("error", false)
                    true
                }
                prepareAsync()
            }
            videoPlayer = mp
            entry.id()
        } catch (_: Exception) {
            releaseVideoPlayer()
            null
        }
    }

    private fun videoPlay() {
        val mp = videoPlayer ?: return
        if (!videoPrepared) return
        try {
            if (!mp.isPlaying) {
                mp.start()
                emitVideoState("playing", false)
                startVideoTicker()
            }
        } catch (_: Exception) {
        }
    }

    private fun videoPause() {
        val mp = videoPlayer ?: return
        if (!videoPrepared) return
        try {
            mainHandler.removeCallbacks(videoTickRunnable)
            if (mp.isPlaying) {
                mp.pause()
            }
            emitVideoState("paused", false)
        } catch (_: Exception) {
        }
    }

    private fun videoSeek(positionMs: Int) {
        val mp = videoPlayer ?: return
        if (!videoPrepared) return
        try {
            val target = positionMs.coerceIn(0, mp.duration.coerceAtLeast(0))
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                mp.seekTo(target.toLong(), MediaPlayer.SEEK_CLOSEST)
            } else {
                mp.seekTo(target)
            }
            emitVideoState(if (mp.isPlaying) "playing" else "paused", false)
        } catch (_: Exception) {
        }
    }

    private fun videoSetSpeed(speed: Float) {
        videoSpeed = speed.coerceIn(0.5f, 2.0f)
        val mp = videoPlayer ?: return
        if (!videoPrepared) return
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            try {
                val wasPlaying = mp.isPlaying
                val params = PlaybackParams().setSpeed(videoSpeed)
                mp.playbackParams = params
                if (!wasPlaying) mp.pause()
            } catch (_: Exception) {
            }
        }
    }

    private fun videoSetMute(muted: Boolean) {
        videoMuted = muted
        val mp = videoPlayer ?: return
        try {
            val v = if (muted) 0f else 1f
            mp.setVolume(v, v)
        } catch (_: Exception) {
        }
    }

    private fun startVideoTicker() {
        mainHandler.removeCallbacks(videoTickRunnable)
        mainHandler.postDelayed(videoTickRunnable, 220L)
    }

    private fun emitVideoState(state: String, completed: Boolean, buffering: Boolean = false) {
        val mp = videoPlayer
        val pos = if (mp != null && videoPrepared) {
            try { mp.currentPosition } catch (_: Exception) { 0 }
        } else 0
        val dur = if (mp != null && videoPrepared) {
            try { mp.duration.coerceAtLeast(0) } catch (_: Exception) { 0 }
        } else 0
        val playing = if (mp != null && videoPrepared) {
            try { mp.isPlaying } catch (_: Exception) { false }
        } else false

        mainHandler.post {
            channel.invokeMethod(
                "onVideoEvent",
                mapOf(
                    "state" to state,
                    "positionMs" to pos,
                    "durationMs" to dur,
                    "videoWidth" to videoWidth,
                    "videoHeight" to videoHeight,
                    "isPlaying" to playing,
                    "isBuffering" to buffering,
                    "completed" to completed
                )
            )
        }
    }

    private fun releaseVideoPlayer() {
        mainHandler.removeCallbacks(videoTickRunnable)
        videoPrepared = false
        try {
            videoPlayer?.stop()
        } catch (_: Exception) {
        }
        try {
            videoPlayer?.release()
        } catch (_: Exception) {
        }
        videoPlayer = null
        try {
            videoSurface?.release()
        } catch (_: Exception) {
        }
        videoSurface = null
        try {
            videoTextureEntry?.release()
        } catch (_: Exception) {
        }
        videoTextureEntry = null
    }

    // --- Built-in Audio Player ---
    private fun audioGetMetadata(path: String): Map<String, Any?> {
        val file = File(path)
        if (!file.exists() || !file.isFile) {
            return emptyMap()
        }
        val retriever = MediaMetadataRetriever()
        return try {
            retriever.setDataSource(path)
            val title = retriever.extractMetadata(MediaMetadataRetriever.METADATA_KEY_TITLE)
                ?.takeIf { it.isNotBlank() }
                ?: file.nameWithoutExtension
            val artist = retriever.extractMetadata(MediaMetadataRetriever.METADATA_KEY_ARTIST)
                ?.takeIf { it.isNotBlank() }
                ?: "Unknown Artist"
            val album = retriever.extractMetadata(MediaMetadataRetriever.METADATA_KEY_ALBUM) ?: ""
            val durStr = retriever.extractMetadata(MediaMetadataRetriever.METADATA_KEY_DURATION)
            val durationMs = durStr?.toLongOrNull() ?: 0L
            val art = retriever.embeddedPicture
            mapOf(
                "title" to title,
                "artist" to artist,
                "album" to album,
                "durationMs" to durationMs,
                "albumArt" to art
            )
        } catch (_: Exception) {
            mapOf(
                "title" to file.nameWithoutExtension,
                "artist" to "Unknown Artist",
                "album" to "",
                "durationMs" to 0L,
                "albumArt" to null
            )
        } finally {
            try {
                retriever.release()
            } catch (_: Exception) {
            }
        }
    }

    private fun audioOpen(path: String): Boolean {
        releaseAudioPlayer()
        val file = File(path)
        if (!file.exists() || !file.isFile) return false
        return try {
            audioPrepared = false
            val mp = MediaPlayer().apply {
                setAudioAttributes(
                    AudioAttributes.Builder()
                        .setUsage(AudioAttributes.USAGE_MEDIA)
                        .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC)
                        .build()
                )
                setDataSource(path)
                isLooping = audioLooping
                setOnPreparedListener { player ->
                    audioPrepared = true
                    player.start()
                    emitAudioState("playing", false)
                    startAudioTicker()
                }
                setOnCompletionListener {
                    if (!isLooping) {
                        mainHandler.removeCallbacks(audioTickRunnable)
                        emitAudioState("completed", true)
                    }
                }
                setOnErrorListener { _, _, _ ->
                    mainHandler.removeCallbacks(audioTickRunnable)
                    emitAudioState("error", false)
                    true
                }
                prepareAsync()
            }
            audioPlayer = mp
            true
        } catch (_: Exception) {
            releaseAudioPlayer()
            false
        }
    }

    private fun audioPlay() {
        val mp = audioPlayer ?: return
        if (!audioPrepared) return
        try {
            if (!mp.isPlaying) {
                mp.start()
                emitAudioState("playing", false)
                startAudioTicker()
            }
        } catch (_: Exception) {
        }
    }

    private fun audioPause() {
        val mp = audioPlayer ?: return
        if (!audioPrepared) return
        try {
            mainHandler.removeCallbacks(audioTickRunnable)
            if (mp.isPlaying) mp.pause()
            emitAudioState("paused", false)
        } catch (_: Exception) {
        }
    }

    private fun audioSeek(positionMs: Int) {
        val mp = audioPlayer ?: return
        if (!audioPrepared) return
        try {
            val target = positionMs.coerceIn(0, mp.duration.coerceAtLeast(0))
            mp.seekTo(target)
            emitAudioState(if (mp.isPlaying) "playing" else "paused", false)
        } catch (_: Exception) {
        }
    }

    private fun audioSetLooping(loop: Boolean) {
        audioLooping = loop
        try {
            audioPlayer?.isLooping = loop
        } catch (_: Exception) {
        }
    }

    private fun startAudioTicker() {
        mainHandler.removeCallbacks(audioTickRunnable)
        mainHandler.postDelayed(audioTickRunnable, 200L)
    }

    private fun emitAudioState(state: String, completed: Boolean) {
        val mp = audioPlayer
        val pos = if (mp != null && audioPrepared) {
            try { mp.currentPosition } catch (_: Exception) { 0 }
        } else 0
        val dur = if (mp != null && audioPrepared) {
            try { mp.duration.coerceAtLeast(0) } catch (_: Exception) { 0 }
        } else 0
        val playing = if (mp != null && audioPrepared) {
            try { mp.isPlaying } catch (_: Exception) { false }
        } else false

        mainHandler.post {
            channel.invokeMethod(
                "onAudioEvent",
                mapOf(
                    "state" to state,
                    "positionMs" to pos,
                    "durationMs" to dur,
                    "isPlaying" to playing,
                    "completed" to completed
                )
            )
        }
    }

    private fun releaseAudioPlayer() {
        mainHandler.removeCallbacks(audioTickRunnable)
        audioPrepared = false
        try {
            audioPlayer?.stop()
        } catch (_: Exception) {
        }
        try {
            audioPlayer?.release()
        } catch (_: Exception) {
        }
        audioPlayer = null
    }

    fun dispose() {
        releaseVideoPlayer()
        releaseAudioPlayer()
        WifiBridgeService.onStopRequested = null
        channel.setMethodCallHandler(null)
        ioExecutor.shutdownNow()
        thumbExecutor.shutdownNow()
        zipExecutor.shutdownNow()
    }

    companion object {
        private const val CHANNEL_NAME = "com.iconicaashu.fyle/native"
        private const val REQUEST_CODE_STORAGE = 4102
        private const val REQUEST_CODE_NOTIFICATIONS = 4103
        private const val REQUEST_CODE_KEYGUARD = 4104

        private val IMAGE_EXTS = setOf("jpg", "jpeg", "png", "gif", "webp", "bmp", "heic", "heif", "avif", "svg", "raw", "dng")
        private val VIDEO_EXTS = setOf("mp4", "mkv", "mov", "avi", "webm", "flv", "wmv", "3gp", "m4v", "ts")
        private val AUDIO_EXTS = setOf("mp3", "m4a", "aac", "wav", "flac", "ogg", "opus", "wma", "amr", "mid")
        private val DOCUMENT_EXTS = setOf(
            "pdf", "doc", "docx", "xls", "xlsx", "ppt", "pptx", "odt", "ods", "odp",
            "txt", "md", "rtf", "csv", "json", "xml", "yaml", "yml", "log", "epub", "html", "htm"
        )
        private val ARCHIVE_EXTS = setOf("zip", "rar", "7z", "tar", "gz", "bz2", "xz", "tgz", "zst", "iso")
        private val ARCHIVE_MIMES = setOf(
            "application/zip",
            "application/x-rar-compressed",
            "application/vnd.rar",
            "application/x-7z-compressed",
            "application/x-tar",
            "application/gzip",
            "application/x-bzip2",
            "application/x-xz"
        )
        private val DOCUMENT_MIMES = setOf(
            "application/pdf",
            "application/msword",
            "application/vnd.openxmlformats-officedocument.wordprocessingml.document",
            "application/vnd.ms-excel",
            "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet",
            "application/vnd.ms-powerpoint",
            "application/vnd.openxmlformats-officedocument.presentationml.presentation",
            "application/json",
            "application/epub+zip"
        )
    }
}
