package com.walkpp.walk_pp

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.net.Uri
import android.os.Build
import android.os.PowerManager
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity(), SensorEventListener {

    companion object {
        private const val METHOD_CHANNEL = "com.walkpp.walk_pp/steps"
        private const val EVENT_CHANNEL = "com.walkpp.walk_pp/step_events"
    }

    private var eventSink: EventChannel.EventSink? = null
    private var sensorManager: SensorManager? = null
    private var foregroundSensorsActive = false
    private var usingStepCounter = false
    private var broadcastReceiverRegistered = false

    private val serviceReceiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context?, intent: Intent?) {
            if (intent?.action == StepTrackingService.ACTION_STEP_UPDATE) {
                emitCurrentSnapshot()
            }
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        sensorManager = getSystemService(Context.SENSOR_SERVICE) as? SensorManager

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, METHOD_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getCapabilities" -> {
                        val caps = StepStore.getCapabilities(this)
                        result.success(
                            mapOf(
                                "hasStepCounter" to caps.hasStepCounter,
                                "hasStepDetector" to caps.hasStepDetector,
                                "hasBarometer" to caps.hasBarometer,
                                "hasActivityPermission" to caps.hasActivityRecognitionPermission,
                                "isBackgroundRunning" to StepTrackingService.isRunning,
                                "isBackgroundEnabled" to StepStore.isBackgroundEnabled(this),
                            )
                        )
                    }
                    "getTodaySnapshot" -> {
                        result.success(buildSnapshotMap())
                    }
                    "getAllNativeDailyRecords" -> {
                        result.success(StepStore.getAllDailyRecords(this))
                    }
                    "startForegroundListening" -> {
                        startForegroundSensors()
                        result.success(true)
                    }
                    "stopForegroundListening" -> {
                        stopForegroundSensors()
                        result.success(true)
                    }
                    "startBackgroundService" -> {
                        val goal = call.argument<Int>("goal") ?: StepStore.getDailyGoal(this)
                        StepStore.setDailyGoal(this, goal)
                        StepStore.setBackgroundEnabled(this, true)
                        try {
                            StepTrackingService.start(this)
                            result.success(true)
                        } catch (e: Exception) {
                            result.error("SERVICE_ERROR", e.message, null)
                        }
                    }
                    "stopBackgroundService" -> {
                        StepStore.setBackgroundEnabled(this, false)
                        StepTrackingService.stop(this)
                        result.success(true)
                    }
                    "updateDailyGoal" -> {
                        val goal = call.argument<Int>("goal") ?: 10000
                        StepStore.setDailyGoal(this, goal)
                        result.success(true)
                    }
                    "clearNativeDailyData" -> {
                        StepStore.clearDailyData(this)
                        emitCurrentSnapshot()
                        result.success(true)
                    }
                    "isIgnoringBatteryOptimizations" -> {
                        val pm = getSystemService(Context.POWER_SERVICE) as? PowerManager
                        val ignoring = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                            pm?.isIgnoringBatteryOptimizations(packageName) == true
                        } else {
                            true
                        }
                        result.success(ignoring)
                    }
                    "requestIgnoreBatteryOptimizations" -> {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                            try {
                                val intent = Intent(
                                    Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS,
                                    Uri.parse("package:$packageName")
                                )
                                startActivity(intent)
                                result.success(true)
                            } catch (_: Exception) {
                                try {
                                    startActivity(Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS))
                                    result.success(true)
                                } catch (e: Exception) {
                                    result.error("BATTERY_SETTINGS_ERROR", e.message, null)
                                }
                            }
                        } else {
                            result.success(true)
                        }
                    }
                    "openSupportEmail" -> {
                        val email = call.argument<String>("email") ?: "iambhuvanesh.a@gmail.com"
                        val subject = call.argument<String>("subject") ?: "Walk++ Support"
                        try {
                            val mailUri = Uri.parse(
                                "mailto:${Uri.encode(email)}?subject=${Uri.encode(subject)}"
                            )
                            val intent = Intent(Intent.ACTION_SENDTO, mailUri)
                            startActivity(intent)
                            result.success(true)
                        } catch (_: Exception) {
                            result.success(false)
                        }
                    }
                    else -> result.notImplemented()
                }
            }

        EventChannel(flutterEngine.dartExecutor.binaryMessenger, EVENT_CHANNEL)
            .setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    eventSink = events
                    registerServiceReceiver()
                    startForegroundSensors()
                    emitCurrentSnapshot()
                }

                override fun onCancel(arguments: Any?) {
                    eventSink = null
                    unregisterServiceReceiver()
                    stopForegroundSensors()
                }
            })
    }

    private fun registerServiceReceiver() {
        if (broadcastReceiverRegistered) return
        val filter = IntentFilter(StepTrackingService.ACTION_STEP_UPDATE)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            registerReceiver(serviceReceiver, filter, Context.RECEIVER_NOT_EXPORTED)
        } else {
            @Suppress("DEPRECATION")
            registerReceiver(serviceReceiver, filter)
        }
        broadcastReceiverRegistered = true
    }

    private fun unregisterServiceReceiver() {
        if (!broadcastReceiverRegistered) return
        try {
            unregisterReceiver(serviceReceiver)
        } catch (_: Exception) {
        }
        broadcastReceiverRegistered = false
    }

    private fun startForegroundSensors() {
        val caps = StepStore.getCapabilities(this)
        if (!caps.hasActivityRecognitionPermission) return
        // If background service is already listening, avoid duplicate registration
        if (StepTrackingService.isRunning) {
            stopForegroundSensors()
            return
        }
        if (foregroundSensorsActive) return
        val sm = sensorManager ?: return

        val stepCounter = sm.getDefaultSensor(Sensor.TYPE_STEP_COUNTER)
        if (stepCounter != null) {
            usingStepCounter = true
            sm.registerListener(this, stepCounter, SensorManager.SENSOR_DELAY_UI)
            foregroundSensorsActive = true
        } else {
            val stepDetector = sm.getDefaultSensor(Sensor.TYPE_STEP_DETECTOR)
            if (stepDetector != null) {
                usingStepCounter = false
                sm.registerListener(this, stepDetector, SensorManager.SENSOR_DELAY_UI)
                foregroundSensorsActive = true
            }
        }

        val pressure = sm.getDefaultSensor(Sensor.TYPE_PRESSURE)
        if (pressure != null) {
            sm.registerListener(this, pressure, SensorManager.SENSOR_DELAY_NORMAL)
            foregroundSensorsActive = true
        }
    }

    private fun stopForegroundSensors() {
        if (!foregroundSensorsActive) return
        sensorManager?.unregisterListener(this)
        foregroundSensorsActive = false
    }

    override fun onSensorChanged(event: SensorEvent?) {
        event ?: return
        // If service started in the meantime, let service handle it exclusively
        if (StepTrackingService.isRunning) {
            stopForegroundSensors()
            return
        }
        when (event.sensor.type) {
            Sensor.TYPE_STEP_COUNTER -> {
                val raw = event.values.firstOrNull()?.toLong() ?: return
                StepStore.processStepCounterValue(this, raw)
                emitCurrentSnapshot()
            }
            Sensor.TYPE_STEP_DETECTOR -> {
                if (!usingStepCounter) {
                    StepStore.processStepDetectorEvent(this)
                    emitCurrentSnapshot()
                }
            }
            Sensor.TYPE_PRESSURE -> {
                val hpa = event.values.firstOrNull() ?: return
                val update = StepStore.processBarometerPressure(this, hpa)
                if (update != null) {
                    emitCurrentSnapshot()
                }
            }
        }
    }

    override fun onAccuracyChanged(sensor: Sensor?, accuracy: Int) {}

    private fun buildSnapshotMap(): Map<String, Any> {
        val caps = StepStore.getCapabilities(this)
        return mapOf(
            "dateKey" to StepStore.todayKey(),
            "steps" to StepStore.getTodaySteps(this),
            "floors" to StepStore.getTodayFloors(this),
            "hasStepCounter" to caps.hasStepCounter,
            "hasStepDetector" to caps.hasStepDetector,
            "hasBarometer" to caps.hasBarometer,
            "hasActivityPermission" to caps.hasActivityRecognitionPermission,
            "isBackgroundRunning" to StepTrackingService.isRunning,
        )
    }

    private fun emitCurrentSnapshot() {
        eventSink?.success(buildSnapshotMap())
    }

    override fun onResume() {
        super.onResume()
        if (eventSink != null) {
            startForegroundSensors()
            emitCurrentSnapshot()
        }
    }

    override fun onDestroy() {
        unregisterServiceReceiver()
        stopForegroundSensors()
        super.onDestroy()
    }
}
