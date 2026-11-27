package com.englishbd.workhourstracker

import android.Manifest
import android.app.Activity
import android.os.Build
import android.content.pm.PackageManager
import android.content.Intent
import android.content.ClipData
import android.content.ActivityNotFoundException
import android.net.Uri
import androidx.core.content.FileProvider
import java.io.File
import java.util.UUID
import android.os.SystemClock
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.util.TimeZone

class MainActivity : FlutterActivity() {
    private var documentResult: MethodChannel.Result? = null
    private var documentBytes: ByteArray? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "englishbd.work_hours/privacy")
            .setMethodCallHandler { call, result ->
                if (call.method != "openPolicy") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                val policy = Uri.parse("https://englishbd.com/privacy#work-hours-tracker")
                try {
                    startActivity(Intent(Intent.ACTION_VIEW, policy))
                    result.success(null)
                } catch (_: ActivityNotFoundException) {
                    result.error("browser", "No browser is available.", null)
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "englishbd.work_hours/clock")
            .setMethodCallHandler { call, result ->
                if (call.method == "sample") {
                    val boot = Settings.Global.getInt(contentResolver, Settings.Global.BOOT_COUNT, -1)
                    result.success(mapOf(
                        "utc" to System.currentTimeMillis(),
                        "elapsed" to SystemClock.elapsedRealtime(),
                        "boot" to boot.takeIf { it >= 0 },
                        "zone" to TimeZone.getDefault().id,
                    ))
                } else {
                    result.notImplemented()
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "englishbd.work_hours/reminders")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "list" -> result.success(Reminders.configured(this))
                    "syncShift" -> {
                        val start = call.argument<Number>("start")?.toLong()
                        Reminders.syncShift(this, start)
                        result.success(null)
                    }
                    "set" -> {
                        val id = call.argument<Int>("id")
                        val minutes = call.argument<Int>("minutes")
                        if (id == null || minutes == null || id !in Reminders.titles || minutes !in -1..1439 || (id == 4 && minutes != -1 && minutes !in 30..720)) {
                            result.error("schedule", "Invalid reminder schedule.", null)
                        } else {
                            Reminders.set(this, id, minutes)
                            if (minutes >= 0 && Build.VERSION.SDK_INT >= 33 &&
                                checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED
                            ) {
                                requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), 1701)
                            }
                            result.success(null)
                        }
                    }
                    else -> result.notImplemented()
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "englishbd.work_hours/documents")
            .setMethodCallHandler { call, result ->
                if (call.method == "share") {
                    shareExport(call.argument<ByteArray>("bytes"), call.argument<String>("name"), result)
                    return@setMethodCallHandler
                }
                val save = call.method == "save"
                if (!save && call.method != "openBackup") {
                    result.notImplemented()
                } else if (documentResult != null) {
                    result.error("busy", "A document picker is already open.", null)
                } else {
                    documentResult = result
                    documentBytes = call.argument<ByteArray>("bytes")
                    val intent = Intent(if (save) Intent.ACTION_CREATE_DOCUMENT else Intent.ACTION_OPEN_DOCUMENT)
                        .addCategory(Intent.CATEGORY_OPENABLE)
                    intent.type = if (save) call.argument<String>("type") else "*/*"
                    if (save) intent.putExtra(Intent.EXTRA_TITLE, call.argument<String>("name"))
                    try {
                        startActivityForResult(intent, if (save) 1601 else 1602)
                    } catch (_: Exception) {
                        documentResult = null
                        documentBytes = null
                        result.error("picker", "The document picker could not open.", null)
                    }
                }
            }
    }

    private fun shareExport(bytes: ByteArray?, name: String?, result: MethodChannel.Result) {
        val mime = when (name) {
            "work-timesheet.pdf" -> "application/pdf"
            "work-timesheet.csv" -> "text/csv"
            else -> null
        }
        if (bytes == null || mime == null || bytes.size > 8 * 1024 * 1024) {
            result.error("share", "The export cannot be shared.", null)
            return
        }
        Thread {
            try {
                val root = File(cacheDir, "shared-exports")
                val old = System.currentTimeMillis() - 24 * 60 * 60 * 1000
                root.listFiles()?.filter { it.lastModified() < old }?.forEach { it.deleteRecursively() }
                val directory = File(root, UUID.randomUUID().toString())
                require(directory.mkdirs())
                val file = File(directory, requireNotNull(name)).apply { writeBytes(bytes) }
                val uri = FileProvider.getUriForFile(this, "$packageName.exports", file)
                val share = Intent(Intent.ACTION_SEND).setType(mime)
                    .putExtra(Intent.EXTRA_STREAM, uri)
                    .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                share.clipData = ClipData.newUri(contentResolver, name, uri)
                runOnUiThread {
                    try {
                        startActivity(Intent.createChooser(share, null))
                        result.success(null)
                    } catch (_: Exception) {
                        result.error("share", "The export cannot be shared.", null)
                    }
                }
            } catch (_: Exception) {
                runOnUiThread { result.error("share", "The export cannot be shared.", null) }
            }
        }.start()
    }

    @Deprecated("Activity result is used by the FlutterActivity document channel")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != 1601 && requestCode != 1602) return
        val result = documentResult ?: return
        val bytes = documentBytes
        val uri = data?.data
        if (resultCode != Activity.RESULT_OK || uri == null) {
            documentResult = null
            documentBytes = null
            result.success(null)
            return
        }
        Thread {
            try {
                val response: Any = if (requestCode == 1601) {
                    requireNotNull(contentResolver.openOutputStream(uri, "wt")).use { it.write(requireNotNull(bytes)) }
                    true
                } else {
                    requireNotNull(contentResolver.openInputStream(uri)).use { input ->
                        val output = ByteArrayOutputStream()
                        val buffer = ByteArray(16384)
                        while (true) {
                            val count = input.read(buffer)
                            if (count == -1) break
                            require(output.size() + count <= 8 * 1024 * 1024)
                            output.write(buffer, 0, count)
                        }
                        output.toByteArray()
                    }
                }
                runOnUiThread {
                    documentResult = null
                    documentBytes = null
                    result.success(response)
                }
            } catch (_: Exception) {
                runOnUiThread {
                    documentResult = null
                    documentBytes = null
                    result.error("document", "The file could not be read or saved. Backups are limited to 8 MB.", null)
                }
            }
        }.start()
    }
}
