package com.folio.folio

import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.DocumentsContract
import android.provider.Settings
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileOutputStream
import java.net.HttpURLConnection
import java.net.URL
import java.util.concurrent.Executors

class MainActivity : FlutterActivity() {
    private val channelName = "com.awraqio.app/native"
    private val ioExecutor = Executors.newSingleThreadExecutor()

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getAppVersionInfo" -> {
                        try {
                            val pInfo = packageManager.getPackageInfo(packageName, 0)
                            val vCode = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                                pInfo.longVersionCode.toInt()
                            } else {
                                @Suppress("DEPRECATION")
                                pInfo.versionCode
                            }
                            result.success(
                                mapOf(
                                    "versionName" to (pInfo.versionName ?: "1.0.0"),
                                    "versionCode" to vCode,
                                    "supportedAbis" to Build.SUPPORTED_ABIS.toList(),
                                )
                            )
                        } catch (e: Exception) {
                            result.error("VERSION_ERROR", e.message, null)
                        }
                    }

                    "canInstallPackages" -> {
                        val allowed = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                            packageManager.canRequestPackageInstalls()
                        } else {
                            true
                        }
                        result.success(allowed)
                    }

                    "persistTreePermission" -> {
                        val rawUri = call.argument<String>("uri")
                        if (rawUri.isNullOrBlank()) {
                            result.success(false)
                            return@setMethodCallHandler
                        }
                        try {
                            val treeUri = Uri.parse(rawUri)
                            contentResolver.takePersistableUriPermission(
                                treeUri,
                                Intent.FLAG_GRANT_READ_URI_PERMISSION
                            )
                            result.success(true)
                        } catch (_: Exception) {
                            result.success(false)
                        }
                    }

                    "readMarkdownFilesFromTree" -> {
                        val rawUri = call.argument<String>("uri")
                        if (rawUri.isNullOrBlank()) {
                            result.success(emptyList<Map<String, String>>())
                            return@setMethodCallHandler
                        }
                        ioExecutor.execute {
                            try {
                                val treeUri = Uri.parse(rawUri)
                                val files = mutableListOf<Map<String, String>>()
                                collectMarkdownDocs(treeUri, DocumentsContract.getTreeDocumentId(treeUri), files, 0)
                                runOnUiThread { result.success(files) }
                            } catch (e: Exception) {
                                runOnUiThread {
                                    result.error("SAF_READ_ERROR", e.message, null)
                                }
                            }
                        }
                    }

                    "downloadAndInstallApk" -> {
                        val urlStr = call.argument<String>("url")
                        val fileName = call.argument<String>("fileName") ?: "awraqio-update.apk"
                        if (urlStr.isNullOrBlank()) {
                            result.error("BAD_URL", "Missing APK download URL.", null)
                            return@setMethodCallHandler
                        }
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
                            !packageManager.canRequestPackageInstalls()
                        ) {
                            val settingsIntent = Intent(
                                Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                                Uri.parse("package:$packageName")
                            ).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            startActivity(settingsIntent)
                            result.success("Allow \"Install unknown apps\" for Awraqio, then tap Update again.")
                            return@setMethodCallHandler
                        }
                        ioExecutor.execute {
                            try {
                                val apkFile = downloadApk(urlStr, fileName)
                                val apkUri = FileProvider.getUriForFile(
                                    this,
                                    "$packageName.fileprovider",
                                    apkFile
                                )
                                val installIntent = Intent(Intent.ACTION_VIEW).apply {
                                    setDataAndType(apkUri, "application/vnd.android.package-archive")
                                    addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                                    addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                                }
                                runOnUiThread {
                                    startActivity(installIntent)
                                    result.success(null)
                                }
                            } catch (e: Exception) {
                                runOnUiThread {
                                    result.error("INSTALL_ERROR", e.message ?: "Download failed.", null)
                                }
                            }
                        }
                    }

                    else -> result.notImplemented()
                }
            }
    }

    private fun collectMarkdownDocs(
        treeUri: Uri,
        parentDocId: String,
        out: MutableList<Map<String, String>>,
        depth: Int,
    ) {
        if (depth > 6 || out.size >= 500) return
        val childrenUri = DocumentsContract.buildChildDocumentsUriUsingTree(treeUri, parentDocId)
        val projection = arrayOf(
            DocumentsContract.Document.COLUMN_DOCUMENT_ID,
            DocumentsContract.Document.COLUMN_DISPLAY_NAME,
            DocumentsContract.Document.COLUMN_MIME_TYPE,
        )
        contentResolver.query(childrenUri, projection, null, null, null)?.use { cursor ->
            while (cursor.moveToNext()) {
                val docId = cursor.getString(0) ?: continue
                val name = cursor.getString(1) ?: ""
                val mime = cursor.getString(2) ?: ""
                if (mime == DocumentsContract.Document.MIME_TYPE_DIR) {
                    collectMarkdownDocs(treeUri, docId, out, depth + 1)
                } else if (
                    name.endsWith(".md", ignoreCase = true) ||
                    mime.equals("text/markdown", ignoreCase = true)
                ) {
                    val docUri = DocumentsContract.buildDocumentUriUsingTree(treeUri, docId)
                    try {
                        contentResolver.openInputStream(docUri)?.bufferedReader(Charsets.UTF_8)?.use { reader ->
                            out.add(mapOf("name" to name, "content" to reader.readText()))
                        }
                    } catch (_: Exception) {
                        // Skip unreadable single notes cleanly.
                    }
                }
            }
        }
    }

    private fun downloadApk(urlStr: String, fileName: String): File {
        val updatesDir = File(cacheDir, "updates").apply { mkdirs() }
        val safeName = fileName.replace(Regex("[^a-zA-Z0-9._-]"), "_")
        val dest = File(updatesDir, safeName)

        var currentUrl = urlStr
        var redirects = 0
        while (redirects < 6) {
            val conn = (URL(currentUrl).openConnection() as HttpURLConnection).apply {
                instanceFollowRedirects = true
                connectTimeout = 15000
                readTimeout = 30000
                setRequestProperty("User-Agent", "Awraqio-Android-Updater")
            }
            val code = conn.responseCode
            if (code in 300..399) {
                val next = conn.getHeaderField("Location") ?: break
                conn.disconnect()
                currentUrl = next
                redirects++
                continue
            }
            if (code !in 200..299) {
                conn.disconnect()
                throw IllegalStateException("Download returned HTTP $code")
            }
            conn.inputStream.use { input ->
                FileOutputStream(dest).use { output ->
                    input.copyTo(output)
                }
            }
            conn.disconnect()
            return dest
        }
        throw IllegalStateException("Too many redirects while downloading update.")
    }

    override fun onDestroy() {
        ioExecutor.shutdown()
        super.onDestroy()
    }
}
