package com.walkpp.walk_pp

import android.content.Context
import android.content.SharedPreferences
import android.content.pm.PackageManager
import android.hardware.Sensor
import android.hardware.SensorManager
import android.os.Build
import android.os.SystemClock
import androidx.core.content.ContextCompat
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

data class SensorCapabilities(
    val hasStepCounter: Boolean,
    val hasStepDetector: Boolean,
    val hasBarometer: Boolean,
    val hasActivityRecognitionPermission: Boolean,
)

data class StepUpdate(
    val dateKey: String,
    val steps: Int,
    val floors: Int,
    val hasStepCounter: Boolean,
    val hasBarometer: Boolean,
)

object StepStore {
    private const val PREFS_NAME = "walk_pp_sensor_store"
    private const val KEY_LAST_SENSOR = "last_sensor_value"
    private const val KEY_LAST_ELAPSED = "last_elapsed_realtime"
    private const val KEY_LAST_STEP_TIME = "last_step_timestamp_ms"
    private const val KEY_BG_ENABLED = "background_tracking_enabled"
    private const val KEY_DAILY_GOAL = "daily_step_goal"
    private const val PREFIX_STEPS = "daily_steps_"
    private const val PREFIX_FLOORS = "daily_floors_"

    // Volatile barometer state (in-memory per session to avoid false weather drift)
    @Volatile
    private var smoothedAltitude: Float? = null
    @Volatile
    private var anchorAltitude: Float? = null
    @Volatile
    private var anchorTimeMs: Long = 0L

    private val lock = Any()

    private fun prefs(context: Context): SharedPreferences =
        context.applicationContext.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)

    fun todayKey(): String =
        SimpleDateFormat("yyyy-MM-dd", Locale.US).format(Date())

    fun getCapabilities(context: Context): SensorCapabilities {
        val sensorManager = context.getSystemService(Context.SENSOR_SERVICE) as? SensorManager
        val hasCounter = sensorManager?.getDefaultSensor(Sensor.TYPE_STEP_COUNTER) != null
        val hasDetector = sensorManager?.getDefaultSensor(Sensor.TYPE_STEP_DETECTOR) != null
        val hasBarometer = sensorManager?.getDefaultSensor(Sensor.TYPE_PRESSURE) != null
        val hasPerm = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            ContextCompat.checkSelfPermission(
                context,
                android.Manifest.permission.ACTIVITY_RECOGNITION
            ) == PackageManager.PERMISSION_GRANTED
        } else {
            true
        }
        return SensorCapabilities(
            hasStepCounter = hasCounter,
            hasStepDetector = hasDetector,
            hasBarometer = hasBarometer,
            hasActivityRecognitionPermission = hasPerm,
        )
    }

    fun isBackgroundEnabled(context: Context): Boolean =
        prefs(context).getBoolean(KEY_BG_ENABLED, false)

    fun setBackgroundEnabled(context: Context, enabled: Boolean) {
        prefs(context).edit().putBoolean(KEY_BG_ENABLED, enabled).apply()
    }

    fun getDailyGoal(context: Context): Int =
        prefs(context).getInt(KEY_DAILY_GOAL, 10000)

    fun setDailyGoal(context: Context, goal: Int) {
        prefs(context).edit().putInt(KEY_DAILY_GOAL, goal.coerceAtLeast(500)).apply()
    }

    fun getTodaySteps(context: Context): Int =
        prefs(context).getInt(PREFIX_STEPS + todayKey(), 0)

    fun getTodayFloors(context: Context): Int =
        prefs(context).getInt(PREFIX_FLOORS + todayKey(), 0)

    fun processStepCounterValue(context: Context, rawStepsSinceBoot: Long): StepUpdate {
        synchronized(lock) {
            val p = prefs(context)
            val lastSensor = p.getLong(KEY_LAST_SENSOR, -1L)
            val lastElapsed = p.getLong(KEY_LAST_ELAPSED, -1L)
            val nowElapsed = SystemClock.elapsedRealtime()
            val key = todayKey()

            val delta: Int = when {
                lastSensor == -1L -> 0
                nowElapsed < lastElapsed || rawStepsSinceBoot < lastSensor -> {
                    // Reboot or hardware sensor counter reset
                    rawStepsSinceBoot.toInt().coerceAtLeast(0)
                }
                else -> (rawStepsSinceBoot - lastSensor).toInt().coerceAtLeast(0)
            }

            val currentSteps = p.getInt(PREFIX_STEPS + key, 0) + delta
            val editor = p.edit()
                .putLong(KEY_LAST_SENSOR, rawStepsSinceBoot)
                .putLong(KEY_LAST_ELAPSED, nowElapsed)

            if (delta > 0) {
                editor.putInt(PREFIX_STEPS + key, currentSteps)
                editor.putLong(KEY_LAST_STEP_TIME, System.currentTimeMillis())
            }
            editor.apply()

            val caps = getCapabilities(context)
            return StepUpdate(
                dateKey = key,
                steps = currentSteps,
                floors = p.getInt(PREFIX_FLOORS + key, 0),
                hasStepCounter = caps.hasStepCounter,
                hasBarometer = caps.hasBarometer,
            )
        }
    }

    fun processStepDetectorEvent(context: Context): StepUpdate {
        synchronized(lock) {
            val p = prefs(context)
            val key = todayKey()
            val currentSteps = p.getInt(PREFIX_STEPS + key, 0) + 1
            p.edit()
                .putInt(PREFIX_STEPS + key, currentSteps)
                .putLong(KEY_LAST_STEP_TIME, System.currentTimeMillis())
                .apply()

            val caps = getCapabilities(context)
            return StepUpdate(
                dateKey = key,
                steps = currentSteps,
                floors = p.getInt(PREFIX_FLOORS + key, 0),
                hasStepCounter = caps.hasStepCounter,
                hasBarometer = caps.hasBarometer,
            )
        }
    }

    fun processBarometerPressure(context: Context, pressureHpa: Float): StepUpdate? {
        synchronized(lock) {
            if (pressureHpa <= 0f) return null
            val rawAltitude = SensorManager.getAltitude(
                SensorManager.PRESSURE_STANDARD_ATMOSPHERE,
                pressureHpa
            )
            val now = System.currentTimeMillis()

            val prevSmoothed = smoothedAltitude
            val newSmoothed = if (prevSmoothed == null) {
                rawAltitude
            } else {
                prevSmoothed * 0.75f + rawAltitude * 0.25f
            }
            smoothedAltitude = newSmoothed

            val currentAnchor = anchorAltitude
            if (currentAnchor == null) {
                anchorAltitude = newSmoothed
                anchorTimeMs = now
                return null
            }

            // Going down resets the lower anchor so subsequent climbs register accurately
            if (newSmoothed < currentAnchor) {
                anchorAltitude = newSmoothed
                anchorTimeMs = now
                return null
            }

            val diffMeters = newSmoothed - currentAnchor
            val climbDurationMs = now - anchorTimeMs
            val p = prefs(context)
            val lastStepTime = p.getLong(KEY_LAST_STEP_TIME, 0L)
            val recentWalking = (now - lastStepTime) < 120_000L

            // ~3.0 meters per floor; require recent walking & reasonable climb duration to avoid weather drift
            if (diffMeters >= 3.0f && recentWalking && climbDurationMs in 2_000L..180_000L) {
                val floorsAdded = (diffMeters / 3.0f).toInt().coerceIn(1, 3)
                val key = todayKey()
                val newFloors = p.getInt(PREFIX_FLOORS + key, 0) + floorsAdded
                p.edit().putInt(PREFIX_FLOORS + key, newFloors).apply()
                anchorAltitude = newSmoothed
                anchorTimeMs = now

                val caps = getCapabilities(context)
                return StepUpdate(
                    dateKey = key,
                    steps = p.getInt(PREFIX_STEPS + key, 0),
                    floors = newFloors,
                    hasStepCounter = caps.hasStepCounter,
                    hasBarometer = caps.hasBarometer,
                )
            } else if (climbDurationMs > 180_000L) {
                // Reset stale anchor to avoid slow barometric weather drift
                anchorAltitude = newSmoothed
                anchorTimeMs = now
            }
            return null
        }
    }

    fun getAllDailyRecords(context: Context): Map<String, Map<String, Int>> {
        val p = prefs(context)
        val result = mutableMapOf<String, MutableMap<String, Int>>()
        for ((k, v) in p.all) {
            if (k.startsWith(PREFIX_STEPS) && v is Int) {
                val dateKey = k.removePrefix(PREFIX_STEPS)
                result.getOrPut(dateKey) { mutableMapOf("steps" to 0, "floors" to 0) }["steps"] = v
            } else if (k.startsWith(PREFIX_FLOORS) && v is Int) {
                val dateKey = k.removePrefix(PREFIX_FLOORS)
                result.getOrPut(dateKey) { mutableMapOf("steps" to 0, "floors" to 0) }["floors"] = v
            }
        }
        return result
    }

    fun clearDailyData(context: Context) {
        synchronized(lock) {
            val p = prefs(context)
            val editor = p.edit()
            for (k in p.all.keys) {
                if (k.startsWith(PREFIX_STEPS) || k.startsWith(PREFIX_FLOORS)) {
                    editor.remove(k)
                }
            }
            editor.remove(KEY_LAST_STEP_TIME)
            editor.apply()
            smoothedAltitude = null
            anchorAltitude = null
            anchorTimeMs = 0L
        }
    }
}
