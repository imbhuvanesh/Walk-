package com.walkpp.walk_pp

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

class BootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent?) {
        val action = intent?.action ?: return
        if (action == Intent.ACTION_BOOT_COMPLETED || action == Intent.ACTION_MY_PACKAGE_REPLACED) {
            if (StepStore.isBackgroundEnabled(context)) {
                val caps = StepStore.getCapabilities(context)
                if (caps.hasActivityRecognitionPermission && (caps.hasStepCounter || caps.hasStepDetector)) {
                    try {
                        StepTrackingService.start(context)
                    } catch (_: Exception) {
                        // Android 12+ background foreground-service restrictions may block boot start
                        // on some OEMs until the user opens the app.
                    }
                }
            }
        }
    }
}
