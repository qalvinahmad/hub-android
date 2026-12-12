package io.github.qalvinahmad.hub_companion

import android.content.Context

/** Small settings shared by the activity, the service and the receivers. */
class Prefs(context: Context) {
    private val store = context.applicationContext
        .getSharedPreferences("hub", Context.MODE_PRIVATE)

    /** Open the app by itself when a desktop starts `hub run`. */
    var autoOpen: Boolean
        get() = store.getBoolean("autoOpen", false)
        set(value) = store.edit().putBoolean("autoOpen", value).apply()

    /**
     * Address of the session in use. Android kills the app when the install
     * permission is granted, so this is how it finds its way back.
     */
    var lastLink: String?
        get() = store.getString("lastLink", null)
        set(value) = store.edit().putString("lastLink", value).apply()

    /** Last desktop session the app opened for, so it opens once per session. */
    var openedSession: String?
        get() = store.getString("openedSession", null)
        set(value) = store.edit().putString("openedSession", value).apply()
}
