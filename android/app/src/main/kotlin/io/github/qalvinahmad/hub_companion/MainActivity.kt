package io.github.qalvinahmad.hub_companion

import android.Manifest
import android.content.ActivityNotFoundException
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import androidx.core.app.NotificationManagerCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import kotlin.concurrent.thread

class MainActivity : FlutterActivity() {
    private val main = Handler(Looper.getMainLooper())
    private var events: EventChannel.EventSink? = null
    private var notificationResult: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger
        MethodChannel(messenger, "hub/native").setMethodCallHandler(::handle)
        EventChannel(messenger, "hub/events").setStreamHandler(
            object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, sink: EventChannel.EventSink) {
                    events = sink
                    sendDesktops(Discovery.current)
                    Discovery.onChanged = ::sendDesktops
                    ApkInstaller.onStatus = { sink.success(mapOf("type" to "install") + it) }
                }

                override fun onCancel(arguments: Any?) = detachEvents()
            },
        )
    }

    private fun sendDesktops(list: List<Desktop>) {
        events?.success(mapOf("type" to "desktops", "desktops" to list.map { it.toMap() }))
    }

    private fun detachEvents() {
        events = null
        Discovery.onChanged = null
        ApkInstaller.onStatus = null
    }

    override fun onStart() {
        super.onStart()
        visible = true
        Discovery.acquire(this, HOLDER)
        if (Prefs(this).autoOpen) DiscoveryService.start(this)
    }

    override fun onResume() {
        super.onResume()
        ApkInstaller.showPendingConfirmation(this)
    }

    override fun onStop() {
        visible = false
        Discovery.release(HOLDER)
        super.onStop()
    }

    override fun onDestroy() {
        detachEvents()
        super.onDestroy()
    }

    private fun handle(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "status" -> result.success(status())
            "setAutoOpen" -> {
                val enabled = call.arguments as Boolean
                Prefs(this).autoOpen = enabled
                if (enabled) DiscoveryService.start(this) else DiscoveryService.stop(this)
                result.success(status())
            }
            "lastLink" -> result.success(Prefs(this).lastLink)
            "setLastLink" -> {
                Prefs(this).lastLink = call.arguments as String?
                result.success(null)
            }
            "requestNotifications" -> requestNotifications(result)
            "openOverlaySettings" ->
                result.success(openSettings(Settings.ACTION_MANAGE_OVERLAY_PERMISSION))
            "openInstallSettings" ->
                result.success(openSettings(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES))
            "openAppSettings" ->
                result.success(openSettings(Settings.ACTION_APPLICATION_DETAILS_SETTINGS))
            "adbStatus" -> result.success(WirelessDebugging.status(this))
            "setWirelessDebugging" -> {
                WirelessDebugging.set(this, call.arguments as Boolean)
                result.success(WirelessDebugging.status(this))
            }
            "openDeveloperSettings" -> result.success(
                openScreen(Intent(Settings.ACTION_APPLICATION_DEVELOPMENT_SETTINGS)),
            )
            "openDeviceInfo" ->
                result.success(openScreen(Intent(Settings.ACTION_DEVICE_INFO_SETTINGS)))
            "install" -> install(File(call.arguments as String), result)
            "launch" -> {
                val intent = packageManager.getLaunchIntentForPackage(call.arguments as String)
                if (intent != null) startActivity(intent)
                result.success(intent != null)
            }
            "uninstall" -> {
                startActivity(Intent(Intent.ACTION_DELETE, Uri.parse("package:${call.arguments}")))
                result.success(null)
            }
            else -> result.notImplemented()
        }
    }

    private fun status() = mapOf(
        "autoOpen" to Prefs(this).autoOpen,
        "canOpenFromBackground" to DiscoveryService.canOpenFromBackground(this),
        "canInstall" to (
            Build.VERSION.SDK_INT < Build.VERSION_CODES.O ||
                packageManager.canRequestPackageInstalls()
        ),
        "notifications" to NotificationManagerCompat.from(this).areNotificationsEnabled(),
    )

    private fun install(apk: File, result: MethodChannel.Result) {
        val context = applicationContext
        thread(name = "hub-install") {
            try {
                ApkInstaller.install(context, apk)
                main.post { result.success(null) }
            } catch (e: Exception) {
                main.post { result.error("install", e.message ?: e.toString(), null) }
            }
        }
    }

    private fun requestNotifications(result: MethodChannel.Result) {
        val needed = Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
            checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) !=
            PackageManager.PERMISSION_GRANTED
        if (!needed || notificationResult != null) {
            result.success(null)
            return
        }
        notificationResult = result
        requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), NOTIFICATION_REQUEST)
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == NOTIFICATION_REQUEST) {
            notificationResult?.success(null)
            notificationResult = null
        }
    }

    /** Opens the one switch that matters instead of the whole Settings app. */
    private fun openSettings(action: String): Boolean =
        openScreen(Intent(action, Uri.parse("package:$packageName")))

    private fun openScreen(intent: Intent): Boolean = try {
        startActivity(intent)
        true
    } catch (_: ActivityNotFoundException) {
        false
    }

    companion object {
        private const val HOLDER = "activity"
        private const val NOTIFICATION_REQUEST = 4201

        /** True while the app is on screen. */
        var visible = false
            private set

        fun intent(context: Context): Intent =
            Intent(context, MainActivity::class.java)
                .setAction(Intent.ACTION_MAIN)
                .addCategory(Intent.CATEGORY_LAUNCHER)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
    }
}
