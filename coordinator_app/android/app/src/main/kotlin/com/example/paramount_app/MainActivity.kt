package com.example.paramount_app

import android.Manifest
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.content.pm.PackageManager
import android.os.Build
import android.os.Environment
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    private val backupChannel = "pesi/registration_backup"
    private val liveLocationChannel = "pesi/live_location"
    private val notificationChannelId = "coordinator_backup_scan"
    private val scanNotificationId = 7401

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        createBackupNotificationChannel()
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, liveLocationChannel)
            .setMethodCallHandler { call, result ->
                try {
                    when (call.method) {
                        "start" -> {
                            val baseUrl = call.argument<String>("baseUrl")
                            val role = call.argument<String>("role")
                            if (baseUrl.isNullOrBlank() || role.isNullOrBlank()) {
                                result.error("INVALID_ARGUMENT", "Missing live location arguments", null)
                            } else {
                                LiveLocationService.start(this, baseUrl, role)
                                result.success(true)
                            }
                        }
                        "stop" -> {
                            LiveLocationService.stop(this)
                            result.success(true)
                        }
                        "isRunning" -> result.success(LiveLocationService.isRunning(this))
                        else -> result.notImplemented()
                    }
                } catch (error: Exception) {
                    result.error("LIVE_LOCATION_ERROR", error.message, null)
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, backupChannel)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "androidSdkVersion" -> result.success(Build.VERSION.SDK_INT)
                    "commonBackupFolders" -> {
                        val root = Environment.getExternalStorageDirectory()
                        result.success(
                            listOf("Documents", "Download", "DCIM", "Pictures")
                                .map { File(root, it).absolutePath }
                        )
                    }
                    "showBackupStatus" -> {
                        val title = call.argument<String>("title")
                        val message = call.argument<String>("message")
                        if (title.isNullOrBlank() || message.isNullOrBlank()) {
                            result.error("INVALID_NOTIFICATION", "Missing notification text", null)
                        } else {
                            result.success(showBackupStatus(title, message))
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun createBackupNotificationChannel() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val channel = NotificationChannel(
            notificationChannelId,
            "Coordinator data backup",
            NotificationManager.IMPORTANCE_LOW
        )
        getSystemService(NotificationManager::class.java).createNotificationChannel(channel)
    }

    private fun showBackupStatus(title: String, message: String): Boolean {
        if (
            Build.VERSION.SDK_INT >= 33 &&
            checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) !=
            PackageManager.PERMISSION_GRANTED
        ) {
            return false
        }
        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(this, notificationChannelId)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(this)
        }
        val notification = builder
            .setSmallIcon(android.R.drawable.stat_sys_upload)
            .setContentTitle(title)
            .setContentText(message)
            .setStyle(Notification.BigTextStyle().bigText(message))
            .setOnlyAlertOnce(true)
            .build()
        getSystemService(NotificationManager::class.java)
            .notify(scanNotificationId, notification)
        return true
    }
}
