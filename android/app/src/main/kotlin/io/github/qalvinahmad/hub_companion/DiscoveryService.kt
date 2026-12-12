package io.github.qalvinahmad.hub_companion

import android.app.KeyguardManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.IBinder
import android.os.PowerManager
import android.os.SystemClock
import android.provider.Settings
import android.util.Log
import androidx.core.app.NotificationCompat
import androidx.core.app.ServiceCompat
import androidx.core.content.ContextCompat

/**
 * Keeps listening for desktops while the app is closed and brings the scanner
 * to the front when one starts `hub run` or Hub for macOS.
 */
class DiscoveryService : Service() {
    private lateinit var prefs: Prefs
    private var notifiedSession: String? = null
    private var lastOpen = -MIN_OPEN_INTERVAL_MS

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onCreate() {
        super.onCreate()
        prefs = Prefs(this)
        createChannels()
        Discovery.onBeacon = ::onBeacon
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val type = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            ServiceInfo.FOREGROUND_SERVICE_TYPE_CONNECTED_DEVICE
        } else {
            0
        }
        ServiceCompat.startForeground(this, LISTENING_ID, listeningNotification(), type)
        if (!prefs.autoOpen) {
            stopSelf()
            return START_NOT_STICKY
        }
        Discovery.acquire(this, HOLDER)
        return START_STICKY
    }

    override fun onDestroy() {
        Discovery.onBeacon = null
        Discovery.release(HOLDER)
        super.onDestroy()
    }

    private fun onBeacon(desktop: Desktop) {
        if (desktop.session == prefs.openedSession) return
        if (MainActivity.visible) {
            markOpened(desktop)
            return
        }

        if (canOpenNow()) {
            // Beacons are unauthenticated, so limit how often they can act.
            val now = SystemClock.elapsedRealtime()
            if (now - lastOpen < MIN_OPEN_INTERVAL_MS) return
            lastOpen = now
            markOpened(desktop)
            Log.i(TAG, "Opening scanner for ${desktop.computer}")
            startActivity(MainActivity.intent(this))
        } else if (notifiedSession != desktop.session) {
            // Locked or not allowed to open by itself: leave a notification.
            // The next beacon after unlocking opens the app if it is allowed.
            notifiedSession = desktop.session
            notificationManager.notify(READY_ID, readyNotification(desktop))
        }
    }

    private fun markOpened(desktop: Desktop) {
        prefs.openedSession = desktop.session
        notificationManager.cancel(READY_ID)
    }

    private fun canOpenNow(): Boolean {
        val screenOn = (getSystemService(Context.POWER_SERVICE) as PowerManager).isInteractive
        val locked = (getSystemService(Context.KEYGUARD_SERVICE) as KeyguardManager).isKeyguardLocked
        return screenOn && !locked && canOpenFromBackground(this)
    }

    private val notificationManager
        get() = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager

    private fun createChannels() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        notificationManager.createNotificationChannel(
            NotificationChannel(
                LISTENING_CHANNEL,
                getString(R.string.channel_listening),
                NotificationManager.IMPORTANCE_MIN,
            ),
        )
        notificationManager.createNotificationChannel(
            NotificationChannel(
                READY_CHANNEL,
                getString(R.string.channel_ready),
                NotificationManager.IMPORTANCE_HIGH,
            ),
        )
    }

    private fun openIntent() = PendingIntent.getActivity(
        this,
        0,
        MainActivity.intent(this),
        PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
    )

    private fun listeningNotification(): Notification =
        NotificationCompat.Builder(this, LISTENING_CHANNEL)
            .setSmallIcon(R.drawable.ic_notification)
            .setContentTitle(getString(R.string.listening_title))
            .setContentText(getString(R.string.listening_text))
            .setContentIntent(openIntent())
            .setOngoing(true)
            .setPriority(NotificationCompat.PRIORITY_MIN)
            .build()

    private fun readyNotification(desktop: Desktop): Notification =
        NotificationCompat.Builder(this, READY_CHANNEL)
            .setSmallIcon(R.drawable.ic_notification)
            .setContentTitle(getString(
                    R.string.ready_title,
                    if (desktop.adb) desktop.computer else desktop.project,
                ))
            .setContentText(getString(R.string.ready_text))
            .setContentIntent(openIntent())
            .setAutoCancel(true)
            .setPriority(NotificationCompat.PRIORITY_HIGH)
            .build()

    companion object {
        private const val TAG = "HubDiscovery"
        private const val HOLDER = "service"
        private const val LISTENING_CHANNEL = "listening"
        private const val READY_CHANNEL = "ready"
        private const val LISTENING_ID = 1
        private const val READY_ID = 2
        private const val MIN_OPEN_INTERVAL_MS = 10_000L

        fun start(context: Context) {
            ContextCompat.startForegroundService(
                context,
                Intent(context, DiscoveryService::class.java),
            )
        }

        fun stop(context: Context) {
            context.stopService(Intent(context, DiscoveryService::class.java))
        }

        /** Android 10+ only lets an app open itself with the overlay permission. */
        fun canOpenFromBackground(context: Context): Boolean =
            Build.VERSION.SDK_INT < Build.VERSION_CODES.Q || Settings.canDrawOverlays(context)
    }
}
