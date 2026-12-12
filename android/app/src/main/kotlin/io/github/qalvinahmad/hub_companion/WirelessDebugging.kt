package io.github.qalvinahmad.hub_companion

import android.Manifest
import android.content.ContentResolver
import android.content.Context
import android.content.pm.PackageManager
import android.os.Build
import android.provider.Settings

/**
 * Android's Wireless debugging switch.
 *
 * Only Settings can pair a new computer. Once a computer is paired it can
 * grant WRITE_SECURE_SETTINGS to this app through adb, after which the app can
 * flip the switch itself. That only ever happens on a tap or a scan, never
 * because of a beacon.
 */
object WirelessDebugging {
    private const val KEY = "adb_wifi_enabled"

    fun status(context: Context) = mapOf(
        "supported" to (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R),
        "developerOptions" to
            isOn(context.contentResolver, Settings.Global.DEVELOPMENT_SETTINGS_ENABLED),
        "enabled" to isOn(context.contentResolver, KEY),
        "canToggle" to canToggle(context),
    )

    fun set(context: Context, enabled: Boolean): Boolean =
        canToggle(context) &&
            Settings.Global.putInt(context.contentResolver, KEY, if (enabled) 1 else 0)

    private fun canToggle(context: Context) =
        Build.VERSION.SDK_INT >= Build.VERSION_CODES.R &&
            context.checkSelfPermission(Manifest.permission.WRITE_SECURE_SETTINGS) ==
            PackageManager.PERMISSION_GRANTED

    private fun isOn(resolver: ContentResolver, key: String): Boolean = try {
        Settings.Global.getInt(resolver, key, 0) == 1
    } catch (_: SecurityException) {
        false // Some Android versions hide this setting from apps.
    }
}
