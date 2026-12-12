package io.github.qalvinahmad.hub_companion

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

/** Starts listening again after a reboot or an update of this app. */
class BootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val known = intent.action == Intent.ACTION_BOOT_COMPLETED ||
            intent.action == Intent.ACTION_MY_PACKAGE_REPLACED
        if (known && Prefs(context).autoOpen) DiscoveryService.start(context)
    }
}
