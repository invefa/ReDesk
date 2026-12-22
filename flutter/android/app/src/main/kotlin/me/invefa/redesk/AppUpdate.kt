package me.invefa.redesk

import android.app.Activity
import android.app.DownloadManager
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.core.content.FileProvider
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.security.MessageDigest
import java.util.concurrent.Executors
import java.util.zip.ZipFile

@Suppress("DEPRECATION")
class AppUpdate(private val activity: Activity) : MethodChannel.MethodCallHandler {
    private val app = activity.applicationContext
    private val downloads = app.getSystemService(Context.DOWNLOAD_SERVICE) as DownloadManager
    private val prefs = app.getSharedPreferences("redesk_update", Context.MODE_PRIVATE)
    private val apk = File(app.cacheDir, "updates/update.apk")
    private val id get() = prefs.getLong("id", -1)
    private val manager = app.packageManager
    private val installed get() = manager.getPackageInfo(app.packageName, PackageManager.GET_SIGNATURES)

    companion object {
        private val worker = Executors.newSingleThreadExecutor()
    }

    init {
        worker.execute {
            if (id != -1L && prefs.getInt("source", -1) != installed.versionCode) clear()
        }
    }

    private fun clear() {
        if (id >= 0) runCatching { downloads.remove(id) }
        apk.delete()
        prefs.edit().clear().commit()
    }

    private fun start(call: MethodCall, local: Boolean = false) {
        val version = requireNotNull(call.argument<String>("version"))
        val hash = requireNotNull(call.argument<String>("hash"))
        val file = requireNotNull(call.argument<String>("file"))
        require(version.matches(Regex("[0-9]+[.][0-9]+[.][0-9]+(-(beta|rc)[.][0-9]+)?")))
        require(hash.matches(Regex("[a-f0-9]{64}")))
        require(listOf("arm64", "arm64-v8a", "x86_64").any { file == "ReDesk-$version-$it.apk" })
        if (!local && id >= 0 && hash == prefs.getString("hash", null) && status()["state"] != "failed") return
        clear()
        val url = Uri.parse("https://github.com/invefa/ReDesk/releases/download/v$version/$file")
        val request = DownloadManager.Request(url).setTitle("ReDesk $version")
            .setDestinationInExternalFilesDir(app, "updates", file)
            .setNotificationVisibility(DownloadManager.Request.VISIBILITY_VISIBLE)
        if (call.argument<Boolean>("wifi") == true) request.setAllowedNetworkTypes(DownloadManager.Request.NETWORK_WIFI)
        val download = if (local) -2L else downloads.enqueue(request)
        prefs.edit().putLong("id", download).putString("hash", hash).putString("version", version)
            .putString("abi", if (file.endsWith("-x86_64.apk")) "x86_64" else "arm64-v8a")
            .putInt("source", installed.versionCode).commit()
    }

    private fun status(): Map<String, Any> {
        if (id == -1L) return mapOf("state" to "idle")
        val version = prefs.getString("version", "")!!
        if (apk.isFile) return mapOf("state" to "ready", "version" to version)
        if (id == -2L) {
            clear()
            return mapOf("state" to "failed")
        }
        downloads.query(DownloadManager.Query().setFilterById(id)).use { cursor ->
            if (cursor == null || !cursor.moveToFirst()) {
                clear()
                return mapOf("state" to "failed")
            }
            fun number(column: String) = cursor.getLong(cursor.getColumnIndexOrThrow(column))
            val state = when (number(DownloadManager.COLUMN_STATUS).toInt()) {
                DownloadManager.STATUS_SUCCESSFUL -> "verify"
                DownloadManager.STATUS_FAILED -> "failed"
                DownloadManager.STATUS_PENDING, DownloadManager.STATUS_PAUSED -> "waiting"
                else -> "downloading"
            }
            return mapOf("state" to state, "version" to version,
                "bytes" to number(DownloadManager.COLUMN_BYTES_DOWNLOADED_SO_FAR),
                "size" to number(DownloadManager.COLUMN_TOTAL_SIZE_BYTES))
        }
    }

    private fun verify(localName: String? = null) {
        val temp = File(apk.parentFile, "incoming.apk")
        try {
            if (!apk.isFile) {
                apk.parentFile!!.mkdirs()
                if (id == -2L) {
                    require(localName != null && localName.matches(Regex("redesk-[0-9]+[.]apk")))
                    check(File(app.cacheDir, localName).renameTo(temp))
                } else {
                    val uri = requireNotNull(downloads.getUriForDownloadedFile(id))
                    requireNotNull(app.contentResolver.openInputStream(uri)).use { input ->
                        temp.outputStream().use { input.copyTo(it) }
                    }
                }
            }
            val source = if (apk.isFile) apk else temp
            val digest = MessageDigest.getInstance("SHA-256")
            source.inputStream().use { input ->
                val buffer = ByteArray(65536)
                while (true) {
                    val n = input.read(buffer)
                    if (n < 0) break
                    digest.update(buffer, 0, n)
                }
            }
            check(digest.digest().joinToString("") { "%02x".format(it) } == prefs.getString("hash", null))
            val info = requireNotNull(manager.getPackageArchiveInfo(source.path, PackageManager.GET_SIGNATURES))
            val current = installed
            check(info.packageName == app.packageName && info.versionName == prefs.getString("version", null))
            check(info.versionCode > current.versionCode)
            check(!info.signatures.isNullOrEmpty() && info.signatures!!.toSet() == current.signatures!!.toSet())
            val abi = prefs.getString("abi", null)
            ZipFile(source).use { check(it.getEntry("lib/$abi/librustdesk.so") != null) }
            if (source == temp) check(temp.renameTo(apk))
        } catch (error: Exception) {
            clear()
            throw error
        } finally {
            temp.delete()
        }
    }

    private fun install(): String {
        if (Build.VERSION.SDK_INT >= 26 && !manager.canRequestPackageInstalls()) {
            activity.startActivity(Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES, Uri.parse("package:" + app.packageName)))
            return "permission"
        }
        val uri = FileProvider.getUriForFile(activity, app.packageName + ".updates", apk)
        activity.startActivity(Intent(Intent.ACTION_VIEW).setDataAndType(uri, "application/vnd.android.package-archive")
            .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION))
        return "installer"
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        worker.execute {
            try {
                when (call.method) {
                    "direct" -> {
                        start(call, local = true)
                        verify(call.argument<String>("localName"))
                    }
                    "start" -> start(call)
                    "cancel" -> clear()
                    "verify", "install" -> verify()
                    "status" -> Unit
                    else -> return@execute activity.runOnUiThread { result.notImplemented() }
                }
                val value = status()
                activity.runOnUiThread {
                    try {
                        if (call.method == "install" && !activity.isFinishing && !activity.isDestroyed) {
                            result.success(mapOf("state" to install()))
                        } else result.success(value)
                    } catch (e: Exception) { result.error("installer", e.message, null) }
                }
            } catch (e: Exception) {
                activity.runOnUiThread { result.error(call.method, e.message, null) }
            }
        }
    }
}
