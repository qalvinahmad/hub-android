package io.github.qalvinahmad.hub_companion

import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.PackageInstaller
import android.os.Build
import androidx.core.content.IntentCompat
import java.io.File
import java.io.IOException

/**
 * Installs an APK through Android's PackageInstaller. This is a normal app
 * install: it needs neither ADB nor developer options.
 */
object ApkInstaller {
    /** Receives status, package name and message for the running install. */
    var onStatus: ((Map<String, Any?>) -> Unit)? = null

    /** Android's confirmation dialog, kept until the app may show it. */
    private var pendingConfirmation: Intent? = null

    /** Copies [apk] into an install session. Call from a background thread. */
    fun install(context: Context, apk: File) {
        val packageName = context.packageManager
            .getPackageArchiveInfo(apk.path, 0)?.packageName
            ?: throw IOException("The downloaded file is not a valid APK.")

        val installer = context.packageManager.packageInstaller
        val params = PackageInstaller.SessionParams(
            PackageInstaller.SessionParams.MODE_FULL_INSTALL,
        ).apply {
            setAppPackageName(packageName)
            setSize(apk.length())
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                // Lets Android skip the dialog when updating an app hub installed.
                setRequireUserAction(PackageInstaller.SessionParams.USER_ACTION_NOT_REQUIRED)
            }
        }
        val id = installer.createSession(params)
        try {
            installer.openSession(id).use { session ->
                session.openWrite("base.apk", 0, apk.length()).use { out ->
                    apk.inputStream().use { it.copyTo(out, 1 shl 16) }
                    session.fsync(out)
                }
                // PackageInstaller fills in the extras, so it must be mutable.
                val mutable =
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) PendingIntent.FLAG_MUTABLE else 0
                val callback = PendingIntent.getBroadcast(
                    context,
                    id,
                    Intent(context, InstallReceiver::class.java)
                        .putExtra(EXTRA_TARGET, packageName),
                    PendingIntent.FLAG_UPDATE_CURRENT or mutable,
                )
                session.commit(callback.intentSender)
            }
        } catch (e: Exception) {
            installer.abandonSession(id)
            throw e
        }
    }

    internal fun confirm(context: Context, intent: Intent) {
        pendingConfirmation = intent
        if (MainActivity.visible || DiscoveryService.canOpenFromBackground(context)) {
            showPendingConfirmation(context)
        }
    }

    /** Shows a confirmation that arrived while the app was in the background. */
    fun showPendingConfirmation(context: Context) {
        val intent = pendingConfirmation ?: return
        pendingConfirmation = null
        context.startActivity(intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
    }

    internal fun finished() {
        pendingConfirmation = null
    }

    internal const val EXTRA_TARGET = "hub.target"
}

/** Receives the progress of an install from PackageInstaller. */
class InstallReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val code = intent.getIntExtra(
            PackageInstaller.EXTRA_STATUS,
            PackageInstaller.STATUS_FAILURE,
        )
        val status = when (code) {
            PackageInstaller.STATUS_PENDING_USER_ACTION -> "confirm"
            PackageInstaller.STATUS_SUCCESS -> "success"
            PackageInstaller.STATUS_FAILURE_ABORTED -> "cancelled"
            PackageInstaller.STATUS_FAILURE_CONFLICT -> "conflict"
            else -> "failed"
        }
        if (code == PackageInstaller.STATUS_PENDING_USER_ACTION) {
            IntentCompat.getParcelableExtra(intent, Intent.EXTRA_INTENT, Intent::class.java)
                ?.let { ApkInstaller.confirm(context, it) }
        } else {
            ApkInstaller.finished()
        }
        ApkInstaller.onStatus?.invoke(
            mapOf(
                "status" to status,
                "package" to (
                    intent.getStringExtra(PackageInstaller.EXTRA_PACKAGE_NAME)
                        ?: intent.getStringExtra(ApkInstaller.EXTRA_TARGET)
                ),
                "message" to intent.getStringExtra(PackageInstaller.EXTRA_STATUS_MESSAGE),
            ),
        )
    }
}
