package com.iarash.planact

import android.app.Service
import android.content.Context
import android.content.Intent
import android.media.AudioAttributes
import android.media.AudioManager
import android.media.MediaPlayer
import android.media.RingtoneManager
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.PowerManager


/** Exists only while alarms are sounding; never starts a Flutter engine. */
class AlarmPlaybackService : Service() {
    companion object {
        private var running: AlarmPlaybackService? = null
        // Shared across service instances: old cleanup precedes a newer claim.
        private val worker = AlarmPlaybackWorker
        fun remove(context: Context, id: String, at: Long? = null) {
            Handler(Looper.getMainLooper()).post { running?.removeRing(id, at) }
        }
        fun stopIfCurrent(context: Context, id: String, at: Long) {
            Handler(Looper.getMainLooper()).post {
                val service = running
                service?.removeRing(id, at)
            }
        }
    }
    private val rings = linkedMapOf<String, Long>()
    private val requests = AlarmClaimRequests()
    private var destroyed = false
    private val handler = Handler(Looper.getMainLooper())
    private var player: MediaPlayer? = null
    private var focus: android.media.AudioFocusRequest? = null
    private var wake: PowerManager.WakeLock? = null
    private val attributes = AudioAttributes.Builder().setUsage(AudioAttributes.USAGE_ALARM)
        .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION).build()

    override fun onCreate() { super.onCreate(); running = this }
    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val id = intent?.getStringExtra("id") ?: run { updateOrStop(); return START_NOT_STICKY }
        val at = intent.getLongExtra("at", -1)
        // Satisfy the foreground deadline before bounded SQLite admission.
        startForeground(AlarmNotifications.foregroundId, AlarmNotifications.build(this, id, at))
        val request = requests.begin(id, at) ?: return START_NOT_STICKY
        val context = applicationContext
        worker.execute {
            val result = runCatching { AlarmStore(context).claim(id, at) }
            // Never interrupt a live admission/SQLite connection on destruction.
            handler.post {
                if (!requests.complete(request)) {
                    if (result.getOrNull() == true) clearRing(id, at)
                    return@post
                }
                if (result.getOrNull() != true) {
                    if (result.isFailure) AlarmNotifications.failure(this, id)
                    requests.cancel(id, at)
                    updateOrStop()
                    return@post
                }
                try {
                    rings[id] = at
                    updateOrStop()
                    if (player == null) startSound() else wake?.acquire(125_000)
                    handler.postDelayed({ removeRing(id, at) }, 120_000)
                } catch (_: Exception) {
                    AlarmNotifications.failure(this, id)
                    removeRing(id, at)
                }
            }
        }
        return START_NOT_STICKY
    }

    private fun startSound() {
        val audio = getSystemService(AudioManager::class.java)
        if (android.os.Build.VERSION.SDK_INT >= 26) {
            focus = android.media.AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN_TRANSIENT)
                .setAudioAttributes(attributes).setOnAudioFocusChangeListener { change ->
                    if (change == AudioManager.AUDIOFOCUS_LOSS) stopSelf()
                }.build()
            check(audio.requestAudioFocus(focus!!) == AudioManager.AUDIOFOCUS_REQUEST_GRANTED)
        }
        wake = getSystemService(PowerManager::class.java).newWakeLock(
            PowerManager.PARTIAL_WAKE_LOCK, "planact:alarm-playback").apply {
                setReferenceCounted(false)
                acquire(125_000)
            }
        player = MediaPlayer()
        player!!.apply {
            setAudioAttributes(attributes)
            setDataSource(this@AlarmPlaybackService, RingtoneManager.getDefaultUri(RingtoneManager.TYPE_ALARM)
                ?: RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION))
            isLooping = true
            setOnErrorListener { _, _, _ -> stopSelf(); true }
            prepare()
            start()
        }
    }

    private fun clearRing(id: String, at: Long) {
        val context = applicationContext
        worker.execute { runCatching { AlarmStore(context).clearRing(id, at) } }
    }

    private fun removeRing(id: String, at: Long? = null) {
        if (destroyed) return
        val cancelled = requests.cancel(id, at)
        val ringingAt = rings[id]
        if (ringingAt != null && (at == null || ringingAt == at)) {
            rings.remove(id)
            clearRing(id, ringingAt)
            AlarmNotifications.cancel(this, id)
        } else if (cancelled) {
            AlarmNotifications.cancel(this, id)
        }
        updateOrStop()
    }

    private fun updateOrStop() {
        if (rings.isEmpty()) {
            // A pending claim keeps the foreground service, not cancelled audio.
            releaseSound()
            if (requests.hasPending) return
            stopForeground(STOP_FOREGROUND_REMOVE)
            stopSelf()
        } else {
            val first = rings.entries.first()
            startForeground(AlarmNotifications.foregroundId, AlarmNotifications.build(this, first.key, first.value))
            val notifications = getSystemService(android.app.NotificationManager::class.java)
            for ((id, at) in rings) {
                if (id != first.key) notifications.notify(id, 0, AlarmNotifications.build(this, id, at))
                else notifications.cancel(id, 0)
            }
        }
    }

    private fun releaseSound() {
        player?.release()
        player = null
        focus?.let { getSystemService(AudioManager::class.java).abandonAudioFocusRequest(it) }
        focus = null
        if (wake?.isHeld == true) wake?.release()
        wake = null
    }

    override fun onDestroy() {
        destroyed = true
        requests.destroy()
        // Keep queued claim completions: they must perform conditional cleanup.
        // Delayed timeouts are harmless after requests.destroy().
        releaseSound()
        for ((id, at) in rings) {
            AlarmNotifications.cancel(this, id)
            clearRing(id, at)
        }
        rings.clear()
        if (running === this) running = null
        super.onDestroy()
    }
}
