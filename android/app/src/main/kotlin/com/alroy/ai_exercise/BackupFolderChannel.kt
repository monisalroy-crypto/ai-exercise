package com.alroy.ai_exercise

import android.app.Activity
import android.content.Intent
import android.net.Uri
import android.provider.DocumentsContract
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/// A folder the person picks once (Android's own folder picker) where the app saves its weekly encrypted backup.
/// Only that folder is reachable, and the person can take the access back in Android settings.
class BackupFolderChannel(private val activity: Activity) {
    private var pending: MethodChannel.Result? = null

    fun register(engine: FlutterEngine) {
        MethodChannel(engine.dartExecutor.binaryMessenger, "ai_exercise/backup_folder").setMethodCallHandler { call, result ->
            try {
                when (call.method) {
                    "pick" -> {
                        pending?.success(null)
                        pending = result
                        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT_TREE).addFlags(
                            Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_GRANT_WRITE_URI_PERMISSION or
                                Intent.FLAG_GRANT_PERSISTABLE_URI_PERMISSION
                        )
                        activity.startActivityForResult(intent, REQUEST)
                    }
                    "has" -> result.success(hasAccess(call.argument<String>("tree")))
                    "list" -> result.success(list(Uri.parse(call.argument<String>("tree")!!)).map { it.first })
                    "write" -> result.success(
                        write(Uri.parse(call.argument<String>("tree")!!), call.argument<String>("name")!!, call.argument<ByteArray>("bytes")!!)
                    )
                    "delete" -> {
                        val tree = Uri.parse(call.argument<String>("tree")!!)
                        val name = call.argument<String>("name")
                        val doc = list(tree).firstOrNull { it.first == name }?.second
                        result.success(doc != null && DocumentsContract.deleteDocument(activity.contentResolver, doc))
                    }
                    "forget" -> {
                        call.argument<String>("tree")?.let {
                            try {
                                activity.contentResolver.releasePersistableUriPermission(
                                    Uri.parse(it),
                                    Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_GRANT_WRITE_URI_PERMISSION
                                )
                            } catch (_: Exception) {
                            }
                        }
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            } catch (e: Exception) {
                result.error("folder", e.message, null)
            }
        }
    }

    /// Call from the activity's onActivityResult. Returns true when it was the folder picker's answer.
    fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?): Boolean {
        if (requestCode != REQUEST) return false
        val uri = data?.data
        if (resultCode == Activity.RESULT_OK && uri != null) {
            activity.contentResolver.takePersistableUriPermission(
                uri,
                Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_GRANT_WRITE_URI_PERMISSION
            )
            pending?.success(uri.toString())
        } else {
            pending?.success(null)
        }
        pending = null
        return true
    }

    private fun hasAccess(tree: String?): Boolean =
        tree != null && activity.contentResolver.persistedUriPermissions.any { it.uri.toString() == tree && it.isWritePermission }

    private fun parent(tree: Uri): Uri =
        DocumentsContract.buildDocumentUriUsingTree(tree, DocumentsContract.getTreeDocumentId(tree))

    /// Files in the folder as (name, document uri).
    private fun list(tree: Uri): List<Pair<String, Uri>> {
        val children = DocumentsContract.buildChildDocumentsUriUsingTree(tree, DocumentsContract.getTreeDocumentId(tree))
        val out = mutableListOf<Pair<String, Uri>>()
        activity.contentResolver.query(
            children,
            arrayOf(DocumentsContract.Document.COLUMN_DOCUMENT_ID, DocumentsContract.Document.COLUMN_DISPLAY_NAME),
            null, null, null
        )?.use { c ->
            while (c.moveToNext()) {
                out.add(c.getString(1) to DocumentsContract.buildDocumentUriUsingTree(tree, c.getString(0)))
            }
        }
        return out
    }

    private fun write(tree: Uri, name: String, bytes: ByteArray): Boolean {
        val doc = DocumentsContract.createDocument(activity.contentResolver, parent(tree), "application/octet-stream", name)
            ?: return false
        activity.contentResolver.openOutputStream(doc, "wt")?.use { it.write(bytes) } ?: return false
        return true
    }

    companion object {
        private const val REQUEST = 4022
    }
}
