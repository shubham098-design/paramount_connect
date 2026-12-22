package com.example.paramount_app

import android.Manifest
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.content.pm.ServiceInfo
import android.location.Location
import android.location.LocationListener
import android.location.LocationManager
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.SystemClock
import androidx.core.content.ContextCompat
import org.json.JSONObject
import java.net.HttpURLConnection
import java.net.URL
import java.util.concurrent.Executors
import java.util.concurrent.atomic.AtomicBoolean
import java.util.concurrent.atomic.AtomicLong

class LiveLocationService : Service() {
    private val handler = Handler(Looper.getMainLooper())
    private val worker = Executors.newSingleThreadExecutor()
    private val isSending = AtomicBoolean(false)
    private val lastSentAt = AtomicLong()
    private var locationManager: LocationManager? = null
    private var locationListener: LocationListener? = null
    private var baseUrl = ""
    private var role = ""

    override fun onCreate() {
        super.onCreate()
        createNotificationChannel()
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        intent?.getStringExtra(EXTRA_BASE_URL)?.let {
            baseUrl = it.trimEnd('/') + "/"
        }
        intent?.getStringExtra(EXTRA_ROLE)?.let { role = it }
        if (baseUrl.isBlank() || role.isBlank()) {
            baseUrl = preferences().getString(KEY_BASE_URL, "").orEmpty()
            role = preferences().getString(KEY_ROLE, "").orEmpty()
        }
        preferences().edit()
            .putString(KEY_BASE_URL, baseUrl)
            .putString(KEY_ROLE, role)
            .putBoolean(KEY_SHARING, true)
            .apply()

        if (baseUrl.isBlank() || role.isBlank() || !isSharingEnabled()) {
            stopSelf()
            return START_NOT_STICKY
        }

        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                startForeground(
                    NOTIFICATION_ID,
                    buildNotification(),
                    ServiceInfo.FOREGROUND_SERVICE_TYPE_LOCATION,
                )
            } else {
                startForeground(NOTIFICATION_ID, buildNotification())
            }
            startLocationUpdates()
        } catch (error: Exception) {
            preferences().edit().putBoolean(KEY_SHARING, false).apply()
            stopSelf()
            return START_NOT_STICKY
        }
        return START_STICKY
    }

    override fun onTaskRemoved(rootIntent: Intent?) {
        super.onTaskRemoved(rootIntent)
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onDestroy() {
        removeLocationUpdates()
        worker.shutdownNow()
        super.onDestroy()
    }

    private fun buildNotification(): Notification {
        val launchIntent = packageManager.getLaunchIntentForPackage(packageName)
        val pendingIntent = launchIntent?.let {
            PendingIntent.getActivity(
                this,
                0,
                it,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )
        }
        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(this, CHANNEL_ID)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(this)
        }
        return builder
            .setSmallIcon(android.R.drawable.ic_menu_mylocation)
            .setContentTitle("Live location sharing is active")
            .setContentText("Tap to open Paramount Connect.")
            .setCategory(Notification.CATEGORY_SERVICE)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setContentIntent(pendingIntent)
            .build()
    }

    private fun startLocationUpdates() {
        removeLocationUpdates()
        val fine = ContextCompat.checkSelfPermission(
            this,
            Manifest.permission.ACCESS_FINE_LOCATION,
        ) == PackageManager.PERMISSION_GRANTED
        val coarse = ContextCompat.checkSelfPermission(
            this,
            Manifest.permission.ACCESS_COARSE_LOCATION,
        ) == PackageManager.PERMISSION_GRANTED
        if (!fine && !coarse) throw SecurityException("Location permission not granted")

        val manager = getSystemService(LOCATION_SERVICE) as LocationManager
        locationManager = manager
        val listener = object : LocationListener {
            override fun onLocationChanged(location: Location) {
                val age = System.currentTimeMillis() - location.time
                if (age <= 90_000 && isSharingEnabled()) sendLocation(location)
            }

            @Deprecated("Deprecated in Android")
            override fun onStatusChanged(provider: String?, status: Int, extras: android.os.Bundle?) = Unit
        }
        locationListener = listener
        val providers = manager.getProviders(true).filter {
            it == LocationManager.GPS_PROVIDER || it == LocationManager.NETWORK_PROVIDER
        }
        if (providers.isEmpty()) throw IllegalStateException("No location provider enabled")
        providers.forEach {
            manager.requestLocationUpdates(it, 30_000L, 0f, listener, Looper.getMainLooper())
        }
    }

    private fun removeLocationUpdates() {
        val manager = locationManager ?: return
        val listener = locationListener ?: return
        try {
            manager.removeUpdates(listener)
        } catch (_: SecurityException) {
        }
        locationListener = null
        locationManager = null
    }

    private fun sendLocation(location: Location) {
        if (!isSending.compareAndSet(false, true)) return
        val now = SystemClock.elapsedRealtime()
        val last = lastSentAt.get()
        if (last != 0L && now - last < 30_000L) {
            isSending.set(false)
            return
        }
        lastSentAt.set(now)
        worker.execute {
            try {
                val payload = JSONObject()
                    .put("latitude", location.latitude)
                    .put("longitude", location.longitude)
                val endpoint = if (role == "client") {
                    "client/live-location/update"
                } else {
                    "coordinator/live-location/update"
                }
                val session = sessionPreferences().getString(SESSION_KEY, null)
                val accessToken = session?.let {
                    try {
                        JSONObject(it).optString("accessToken")
                    } catch (_: Exception) {
                        ""
                    }
                }.orEmpty()
                if (accessToken.isNotEmpty()) {
                    post(endpoint, payload, accessToken)
                }
            } finally {
                isSending.set(false)
            }
        }
    }

    private fun post(path: String, payload: JSONObject, accessToken: String): Int {
        val connection = URL(baseUrl + path).openConnection() as HttpURLConnection
        return try {
            connection.requestMethod = "POST"
            connection.connectTimeout = 15_000
            connection.readTimeout = 15_000
            connection.doOutput = true
            connection.setRequestProperty("Content-Type", "application/json")
            connection.setRequestProperty("Authorization", "Bearer $accessToken")
            connection.outputStream.use { it.write(payload.toString().toByteArray()) }
            val responseCode = connection.responseCode
            if (responseCode in 400..499) {
                val errorBody = connection.errorStream?.bufferedReader()?.use { it.readText() }
                val errorCode = try {
                    JSONObject(errorBody.orEmpty()).optString("code")
                } catch (_: Exception) {
                    ""
                }
                if (errorCode == "ACCOUNT_INACTIVE" || errorCode == "ACCOUNT_DELETED") {
                    preferences().edit().putBoolean(KEY_SHARING, false).apply()
                    stopSelf()
                }
            }
            responseCode
        } finally {
            connection.disconnect()
        }
    }

    private fun createNotificationChannel() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val channel = NotificationChannel(
            CHANNEL_ID,
            "Live location sharing",
            NotificationManager.IMPORTANCE_LOW,
        )
        channel.setShowBadge(false)
        getSystemService(NotificationManager::class.java).createNotificationChannel(channel)
    }

    private fun preferences() =
        getSharedPreferences(SERVICE_PREFERENCES, Context.MODE_PRIVATE)

    private fun sessionPreferences() =
        getSharedPreferences(SESSION_PREFERENCES, Context.MODE_PRIVATE)

    private fun isSharingEnabled() =
        preferences().getBoolean(KEY_SHARING, false)

    companion object {
        private const val EXTRA_BASE_URL = "baseUrl"
        private const val EXTRA_ROLE = "role"
        private const val SERVICE_PREFERENCES = "pesi_live_location"
        private const val SESSION_PREFERENCES = "FlutterSharedPreferences"
        private const val SESSION_KEY = "flutter.auth_session"
        private const val KEY_BASE_URL = "baseUrl"
        private const val KEY_ROLE = "role"
        private const val KEY_SHARING = "sharingEnabled"
        private const val CHANNEL_ID = "pesi_live_location"
        private const val NOTIFICATION_ID = 7402

        fun start(context: Context, baseUrl: String, role: String) {
            context.getSharedPreferences(SERVICE_PREFERENCES, Context.MODE_PRIVATE)
                .edit()
                .putString(KEY_BASE_URL, baseUrl.trimEnd('/') + "/")
                .putString(KEY_ROLE, role)
                .putBoolean(KEY_SHARING, true)
                .apply()
            val intent = Intent(context, LiveLocationService::class.java)
                .putExtra(EXTRA_BASE_URL, baseUrl)
                .putExtra(EXTRA_ROLE, role)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                context.startForegroundService(intent)
            } else {
                context.startService(intent)
            }
        }

        fun stop(context: Context) {
            context.getSharedPreferences(SERVICE_PREFERENCES, Context.MODE_PRIVATE)
                .edit()
                .putBoolean(KEY_SHARING, false)
                .apply()
            context.stopService(Intent(context, LiveLocationService::class.java))
        }

        fun isRunning(context: Context): Boolean =
            context.getSharedPreferences(SERVICE_PREFERENCES, Context.MODE_PRIVATE)
                .getBoolean(KEY_SHARING, false)
    }
}
