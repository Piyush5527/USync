package com.usync.usync

import android.app.KeyguardManager
import android.app.NotificationManager
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.Bundle
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/** Shows the app over the lock screen only while a Very High alarm is open. */
class MainActivity : FlutterActivity() {
    private var widgetChannel: MethodChannel? = null

    /** A widget tap waiting for the app to take it. */
    private var widgetAction: Map<String, Any>? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        // A recreated activity still has the old intent: do not repeat it.
        if (savedInstanceState == null) readWidgetAction(intent)
        super.onCreate(savedInstanceState)
        showIfAlarm(intent)
    }

    override fun onNewIntent(intent: Intent) {
        showIfAlarm(intent)
        super.onNewIntent(intent)
        readWidgetAction(intent)
        if (widgetAction != null) widgetChannel?.invokeMethod("actionArrived", null)
    }

    private fun readWidgetAction(intent: Intent?) {
        val id = intent?.getStringExtra(WidgetData.EXTRA_EVENT) ?: return
        // Reopening from recent apps replays the intent too.
        if (intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY == 0) {
            widgetAction = mapOf(
                "eventId" to id,
                "complete" to intent.getBooleanExtra(WidgetData.EXTRA_COMPLETE, false),
            )
        }
        intent.removeExtra(WidgetData.EXTRA_EVENT)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "usync/alarm")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "canUseFullScreen" -> result.success(canUseFullScreen())
                    "endAlarm" -> {
                        endAlarm()
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
        widgetChannel =
            MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "usync/widget")
        widgetChannel?.setMethodCallHandler { call, result ->
            when (call.method) {
                "update", "clear" -> {
                    WidgetData.save(applicationContext, call.arguments as String?)
                    result.success(null)
                }
                "takeAction" -> {
                    result.success(widgetAction)
                    widgetAction = null
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun canUseFullScreen(): Boolean =
        Build.VERSION.SDK_INT < Build.VERSION_CODES.UPSIDE_DOWN_CAKE ||
            (getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager)
                .canUseFullScreenIntent()

    private fun showIfAlarm(intent: Intent?) {
        if (intent?.getStringExtra("payload")?.startsWith("alarm:") == true) {
            setOverLockScreen(true)
        }
    }

    private fun endAlarm() {
        setOverLockScreen(false)
        // So a recreated activity does not come back over the lock screen.
        intent?.removeExtra("payload")
        val keyguard = getSystemService(Context.KEYGUARD_SERVICE) as KeyguardManager
        if (keyguard.isKeyguardLocked) moveTaskToBack(true)
    }

    @Suppress("DEPRECATION")
    private fun setOverLockScreen(on: Boolean) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O_MR1) {
            setShowWhenLocked(on)
            setTurnScreenOn(on)
        } else {
            val flags = WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED or
                WindowManager.LayoutParams.FLAG_TURN_SCREEN_ON
            if (on) window.addFlags(flags) else window.clearFlags(flags)
        }
    }
}
