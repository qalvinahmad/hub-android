package io.github.qalvinahmad.hub_companion

import android.content.Context
import android.net.wifi.WifiManager
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import android.util.Log
import org.json.JSONException
import org.json.JSONObject
import java.io.IOException
import java.net.DatagramPacket
import java.net.DatagramSocket
import java.net.InetSocketAddress
import java.net.SocketTimeoutException

/** A computer on this Wi-Fi that is running `hub run` or Hub for macOS. */
data class Desktop(
    val session: String,
    val project: String,
    val computer: String,
    val address: String,
    /** True for Hub for macOS, which pairs ADB instead of serving a build. */
    val adb: Boolean,
    val lastSeen: Long,
) {
    fun toMap() = mapOf(
        "session" to session,
        "project" to project,
        "computer" to computer,
        "address" to address,
        "adb" to adb,
    )
}

/**
 * Listens for the UDP beacon `hub run` and Hub for macOS send every two
 * seconds.
 *
 * The beacon never carries the session token: it only says "a desktop is
 * here". Access to the build still needs the QR code.
 *
 * Shared by the activity and the background service; the socket is open while
 * at least one of them holds it. All state is touched on the main thread.
 */
object Discovery {
    private const val TAG = "HubDiscovery"
    private const val PORT = 8788
    private const val EXPIRY_MS = 8_000L
    private const val MAX_DESKTOPS = 10

    private val main = Handler(Looper.getMainLooper())
    private val holders = mutableSetOf<String>()
    private val desktops = LinkedHashMap<String, Desktop>()
    private var worker: Worker? = null

    /** Called when the list of visible desktops changes. */
    var onChanged: ((List<Desktop>) -> Unit)? = null

    /** Called for every beacon, so the service can retry after an unlock. */
    var onBeacon: ((Desktop) -> Unit)? = null

    val current: List<Desktop> get() = desktops.values.toList()

    fun acquire(context: Context, holder: String) {
        holders += holder
        if (worker == null) {
            worker = Worker(context.applicationContext).also { it.start() }
        }
    }

    fun release(holder: String) {
        holders -= holder
        if (holders.isEmpty()) {
            worker?.shutdown()
            worker = null
            desktops.clear()
            onChanged?.invoke(current)
        }
    }

    private fun received(desktop: Desktop) {
        if (worker == null) return
        val previous = desktops[desktop.session]
        if (previous == null && desktops.size >= MAX_DESKTOPS) return
        desktops[desktop.session] = desktop
        if (previous?.copy(lastSeen = desktop.lastSeen) != desktop) onChanged?.invoke(current)
        onBeacon?.invoke(desktop)
    }

    private fun prune() {
        val limit = SystemClock.elapsedRealtime() - EXPIRY_MS
        if (desktops.values.removeAll { it.lastSeen < limit }) onChanged?.invoke(current)
    }

    private fun parse(text: String, address: String): Desktop? = try {
        val json = JSONObject(text)
        val session = json.optString("session")
        if (json.optString("app") != "hub" || session.isEmpty()) {
            null
        } else {
            Desktop(
                session = session.take(64),
                project = json.optString("project").take(80),
                computer = json.optString("computer").take(80),
                address = address,
                adb = json.optString("kind") == "adb",
                lastSeen = SystemClock.elapsedRealtime(),
            )
        }
    } catch (_: JSONException) {
        null
    }

    private class Worker(context: Context) : Thread("hub-discovery") {
        // Without this lock most phones drop broadcast packets to save power.
        private val lock = (context.getSystemService(Context.WIFI_SERVICE) as WifiManager)
            .createMulticastLock("hub-discovery")
            .apply { setReferenceCounted(false) }

        @Volatile private var running = true
        @Volatile private var socket: DatagramSocket? = null

        fun shutdown() {
            running = false
            socket?.close()
            interrupt()
        }

        override fun run() {
            lock.acquire()
            try {
                while (running) {
                    try {
                        listen()
                    } catch (e: IOException) {
                        if (!running) break
                        Log.w(TAG, "Socket closed, retrying", e)
                        try {
                            sleep(3_000)
                        } catch (_: InterruptedException) {
                            break
                        }
                    }
                }
            } finally {
                lock.release()
            }
        }

        private fun listen() {
            DatagramSocket(null).use { s ->
                socket = s
                s.reuseAddress = true
                s.bind(InetSocketAddress(PORT))
                s.soTimeout = 2_000
                val buffer = ByteArray(2048)
                while (running) {
                    try {
                        val packet = DatagramPacket(buffer, buffer.size)
                        s.receive(packet)
                        val text = String(packet.data, 0, packet.length, Charsets.UTF_8)
                        parse(text, packet.address.hostAddress ?: "")
                            ?.let { main.post { received(it) } }
                    } catch (_: SocketTimeoutException) {
                        // Nothing heard; fall through and expire old entries.
                    }
                    main.post { prune() }
                }
            }
        }
    }
}
