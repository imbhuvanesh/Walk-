package com.walkpp.walk_pp

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.os.Build
import android.os.IBinder
import androidx.core.app.NotificationCompat
import java.text.NumberFormat
import java.util.Locale

class StepTrackingService : Service(), SensorEventListener {

    companion object {
        const val CHANNEL_ID = "walk_pp_step_tracking"
        const val NOTIFICATION_ID = 1001
        const val ACTION_START = "com.walkpp.walk_pp.action.START_STEP_SERVICE"
        const val ACTION_STOP = "com.walkpp.walk_pp.action.STOP_STEP_SERVICE"
        const val ACTION_STEP_UPDATE = "com.walkpp.walk_pp.action.STEP_UPDATE"
        const val EXTRA_STEPS = "extra_steps"
        const val EXTRA_FLOORS = "extra_floors"

        @Volatile
        var isRunning: Boolean = false
            private set

        fun start(context: Context) {
            val intent = Intent(context, StepTrackingService::class.java).apply {
                action = ACTION_START
            }
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                context.startForegroundService(intent)
            } else {
                context.startService(intent)
            }
        }

        fun stop(context: Context) {
            val intent = Intent(context, StepTrackingService::class.java).apply {
                action = ACTION_STOP
            }
            context.stopService(intent)
        }
    }

    private var sensorManager: SensorManager? = null
    private var usingStepCounter = false
    private var lastNotifiedSteps = -1

    override fun onCreate() {
        super.onCreate()
        createNotificationChannel()
        sensorManager = getSystemService(Context.SENSOR_SERVICE) as? SensorManager
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent?.action == ACTION_STOP) {
            stopSelf()
            return START_NOT_STICKY
        }

        val caps = StepStore.getCapabilities(this)
        if (!caps.hasActivityRecognitionPermission || (!caps.hasStepCounter && !caps.hasStepDetector)) {
            stopSelf()
            return START_NOT_STICKY
        }

        val notification = buildNotification(
            StepStore.getTodaySteps(this),
            StepStore.getDailyGoal(this)
        )

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            startForeground(
                NOTIFICATION_ID,
                notification,
                ServiceInfo.FOREGROUND_SERVICE_TYPE_HEALTH
            )
        } else {
            startForeground(NOTIFICATION_ID, notification)
        }

        isRunning = true
        registerSensors()
        return START_STICKY
    }

    private fun registerSensors() {
        val sm = sensorManager ?: return
        sm.unregisterListener(this)

        val stepCounter = sm.getDefaultSensor(Sensor.TYPE_STEP_COUNTER)
        if (stepCounter != null) {
            usingStepCounter = true
            // 5-second max batch latency reduces battery drain on hardware step counter
            sm.registerListener(this, stepCounter, SensorManager.SENSOR_DELAY_NORMAL, 5_000_000)
        } else {
            val stepDetector = sm.getDefaultSensor(Sensor.TYPE_STEP_DETECTOR)
            if (stepDetector != null) {
                usingStepCounter = false
                sm.registerListener(this, stepDetector, SensorManager.SENSOR_DELAY_NORMAL)
            }
        }

        val pressure = sm.getDefaultSensor(Sensor.TYPE_PRESSURE)
        if (pressure != null) {
            sm.registerListener(this, pressure, SensorManager.SENSOR_DELAY_NORMAL, 5_000_000)
        }
    }

    override fun onSensorChanged(event: SensorEvent?) {
        event ?: return
        when (event.sensor.type) {
            Sensor.TYPE_STEP_COUNTER -> {
                val raw = event.values.firstOrNull()?.toLong() ?: return
                val update = StepStore.processStepCounterValue(this, raw)
                notifyUpdate(update)
            }
            Sensor.TYPE_STEP_DETECTOR -> {
                if (!usingStepCounter) {
                    val update = StepStore.processStepDetectorEvent(this)
                    notifyUpdate(update)
                }
            }
            Sensor.TYPE_PRESSURE -> {
                val hpa = event.values.firstOrNull() ?: return
                val update = StepStore.processBarometerPressure(this, hpa)
                if (update != null) {
                    notifyUpdate(update)
                }
            }
        }
    }

    override fun onAccuracyChanged(sensor: Sensor?, accuracy: Int) {}

    private fun notifyUpdate(update: StepUpdate) {
        if (update.steps != lastNotifiedSteps) {
            lastNotifiedSteps = update.steps
            val nm = getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager
            nm?.notify(
                NOTIFICATION_ID,
                buildNotification(update.steps, StepStore.getDailyGoal(this))
            )
        }
        val broadcast = Intent(ACTION_STEP_UPDATE).apply {
            setPackage(packageName)
            putExtra(EXTRA_STEPS, update.steps)
            putExtra(EXTRA_FLOORS, update.floors)
        }
        sendBroadcast(broadcast)
    }

    private fun createNotificationChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                CHANNEL_ID,
                "Step Tracking",
                NotificationManager.IMPORTANCE_LOW
            ).apply {
                description = "Shows daily step progress while tracking in the background"
                setShowBadge(false)
            }
            val nm = getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager
            nm?.createNotificationChannel(channel)
        }
    }

    private fun buildNotification(steps: Int, goal: Int): Notification {
        val launchIntent = Intent(this, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        val pendingIntent = PendingIntent.getActivity(
            this,
            0,
            launchIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val formattedSteps = NumberFormat.getIntegerInstance(Locale.getDefault()).format(steps)
        val pct = if (goal > 0) ((steps * 100.0) / goal).toInt().coerceAtMost(999) else 0

        return NotificationCompat.Builder(this, CHANNEL_ID)
            .setSmallIcon(android.R.drawable.ic_menu_directions)
            .setContentTitle("Walk++ • $formattedSteps steps")
            .setContentText("$pct% of your daily goal")
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setSilent(true)
            .setPriority(NotificationCompat.PRIORITY_LOW)
            .setContentIntent(pendingIntent)
            .build()
    }

    override fun onDestroy() {
        isRunning = false
        sensorManager?.unregisterListener(this)
        super.onDestroy()
    }

    override fun onBind(intent: Intent?): IBinder? = null
}
