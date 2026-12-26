package com.usync.usync

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.text.format.DateFormat
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Locale
import org.json.JSONObject

/** The data the app saved for the widgets, and what they share. */
object WidgetData {
    private const val PREFS = "usync_widget"
    private const val KEY = "data"
    const val EXTRA_EVENT = "usync_event"
    const val EXTRA_COMPLETE = "usync_complete"

    data class Item(
        val id: String,
        val date: String,
        val minutes: Int?,
        val title: String,
        val level: Int,
    )

    /** Null removes the data, for example on sign-out. Redraws every widget. */
    fun save(context: Context, payload: String?) {
        val editor = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit()
        if (payload == null) editor.remove(KEY) else editor.putString(KEY, payload)
        editor.apply()

        val manager = AppWidgetManager.getInstance(context)
        fun ids(provider: Class<*>) =
            manager.getAppWidgetIds(ComponentName(context, provider))
        ids(CalendarWidgetProvider::class.java)
            .forEach { CalendarWidgetProvider.render(context, manager, it) }
        ids(NextTaskWidgetProvider::class.java)
            .forEach { NextTaskWidgetProvider.render(context, manager, it) }
    }

    /** Null when there is no data, so nobody is signed in. */
    fun load(context: Context): List<Item>? {
        val raw = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            .getString(KEY, null) ?: return null
        return try {
            val items = JSONObject(raw).getJSONArray("items")
            (0 until items.length()).map {
                val item = items.getJSONObject(it)
                Item(
                    item.optString("id"),
                    item.getString("date"),
                    if (item.isNull("minutes")) null else item.getInt("minutes"),
                    item.getString("title"),
                    item.getInt("level"),
                )
            }
        } catch (e: org.json.JSONException) {
            null
        }
    }

    fun colorOf(context: Context, level: Int): Int = context.getColor(
        when (level) {
            0 -> R.color.widget_primary
            1 -> R.color.widget_priority_normal
            2 -> R.color.widget_priority_high
            else -> R.color.widget_priority_very_high
        },
    )

    fun iso(day: Calendar): String = String.format(
        Locale.US, "%04d-%02d-%02d",
        day.get(Calendar.YEAR), day.get(Calendar.MONTH) + 1, day.get(Calendar.DAY_OF_MONTH),
    )

    fun format(pattern: String, day: Calendar): String =
        SimpleDateFormat(
            DateFormat.getBestDateTimePattern(Locale.getDefault(), pattern),
            Locale.getDefault(),
        ).format(day.time)

    fun minutesNow(now: Calendar): Int =
        now.get(Calendar.HOUR_OF_DAY) * 60 + now.get(Calendar.MINUTE)

    /** "Today · 5:00 PM" */
    fun whenText(context: Context, item: Item, today: Calendar): String {
        val day = Calendar.getInstance().apply {
            time = SimpleDateFormat("yyyy-MM-dd", Locale.US).parse(item.date)!!
        }
        val parts = mutableListOf(
            if (item.date == iso(today)) context.getString(R.string.widget_today)
            else format("EEEdMMM", day),
        )
        item.minutes?.let {
            day.set(Calendar.HOUR_OF_DAY, it / 60)
            day.set(Calendar.MINUTE, it % 60)
            parts.add(DateFormat.getTimeFormat(context).format(day.time))
        }
        return parts.joinToString(" · ")
    }

    /**
     * Opens the app, optionally on a task. Each different use needs its own
     * [requestCode], or one replaces the other's extras.
     */
    fun openApp(
        context: Context,
        requestCode: Int,
        eventId: String? = null,
        complete: Boolean = false,
    ): PendingIntent {
        val intent = context.packageManager.getLaunchIntentForPackage(context.packageName)!!
            .addFlags(
                Intent.FLAG_ACTIVITY_NEW_TASK or
                    Intent.FLAG_ACTIVITY_CLEAR_TOP or
                    Intent.FLAG_ACTIVITY_SINGLE_TOP,
            )
        if (eventId != null) {
            intent.putExtra(EXTRA_EVENT, eventId).putExtra(EXTRA_COMPLETE, complete)
        }
        return PendingIntent.getActivity(
            context,
            requestCode,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
    }
}
