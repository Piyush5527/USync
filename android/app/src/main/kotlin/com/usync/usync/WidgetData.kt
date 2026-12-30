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
    private const val TICKS = "ticks"
    const val EXTRA_EVENT = "usync_event"
    const val EXTRA_COMPLETE = "usync_complete"
    const val EXTRA_CREATE = "usync_create"
    const val EXTRA_DATE = "usync_date"

    data class Item(
        val id: String,
        val date: String,
        val minutes: Int?,
        val title: String,
        val level: Int,
        /** From Google Calendar: never overdue. */
        val expires: Boolean,
    )

    data class Todo(
        val id: String,
        val title: String,
        val date: String?,
        val minutes: Int?,
        val level: Int,
        val series: Boolean,
        /** From Google Calendar: shown on its own day only. */
        val expires: Boolean,
        /** The reminder to stop when ticked. */
        val key: String?,
    ) {
        /** One repeat of a series is ticked on its own. */
        val tickId: String get() = if (series) "$id|$date" else id
    }

    private fun prefs(context: Context) =
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    /** Null removes the data, for example on sign-out. Redraws every widget. */
    fun save(context: Context, payload: String?) {
        val editor = prefs(context).edit()
        if (payload == null) {
            editor.remove(KEY).remove(TICKS)
        } else {
            editor.putString(KEY, payload)
        }
        editor.apply()
        redraw(context)
    }

    fun redraw(context: Context) {
        val manager = AppWidgetManager.getInstance(context)
        fun ids(provider: Class<*>) =
            manager.getAppWidgetIds(ComponentName(context, provider))
        ids(CalendarWidgetProvider::class.java)
            .forEach { CalendarWidgetProvider.render(context, manager, it) }
        ids(NextTaskWidgetProvider::class.java)
            .forEach { NextTaskWidgetProvider.render(context, manager, it) }
        ids(TodoWidgetProvider::class.java)
            .forEach { TodoWidgetProvider.render(context, manager, it) }
    }

    private fun payload(context: Context): JSONObject? {
        val raw = prefs(context).getString(KEY, null) ?: return null
        return try {
            JSONObject(raw)
        } catch (e: org.json.JSONException) {
            null
        }
    }

    /** Null when nobody is signed in, or the data is from an older version. */
    fun loadTodos(context: Context): List<Todo>? {
        val todos = payload(context)?.optJSONArray("todos") ?: return null
        return (0 until todos.length()).map {
            val todo = todos.getJSONObject(it)
            Todo(
                todo.getString("id"),
                todo.getString("title"),
                if (todo.isNull("date")) null else todo.getString("date"),
                if (todo.isNull("minutes")) null else todo.getInt("minutes"),
                todo.getInt("level"),
                todo.getBoolean("series"),
                todo.optBoolean("expires"),
                if (todo.isNull("key")) null else todo.getString("key"),
            )
        }
    }

    /** Ticks made on the widget that the app has not saved yet. */
    private fun ticks(context: Context): JSONObject =
        JSONObject(prefs(context).getString(TICKS, null) ?: "{}")

    fun ticked(context: Context): Set<String> = ticks(context).keys().asSequence().toSet()

    /** False if it was ticked already. */
    fun addTick(context: Context, todo: Todo): Boolean {
        val ticks = ticks(context)
        if (ticks.has(todo.tickId)) return false
        ticks.put(
            todo.tickId,
            JSONObject()
                .put("eventId", todo.id)
                .put("date", todo.date ?: JSONObject.NULL)
                .put("minutes", todo.minutes ?: JSONObject.NULL)
                .put("series", todo.series)
                .put("key", todo.key ?: JSONObject.NULL),
        )
        prefs(context).edit().putString(TICKS, ticks.toString()).apply()
        return true
    }

    fun pendingTicks(context: Context): List<Map<String, Any?>> {
        val ticks = ticks(context)
        return ticks.keys().asSequence().map {
            val tick = ticks.getJSONObject(it)
            mapOf(
                "tickId" to it,
                "eventId" to tick.getString("eventId"),
                "date" to if (tick.isNull("date")) null else tick.getString("date"),
                "minutes" to if (tick.isNull("minutes")) null else tick.getInt("minutes"),
                "series" to tick.getBoolean("series"),
                "key" to if (tick.isNull("key")) null else tick.getString("key"),
            )
        }.toList()
    }

    /** The app has dealt with these; their rows go too, so none comes back. */
    fun dropTicks(context: Context, tickIds: List<String>) {
        val ticks = ticks(context)
        val dropped = tickIds.mapNotNull { id ->
            ticks.optJSONObject(id)?.let { id to it }
        }.toMap()
        tickIds.forEach { ticks.remove(it) }
        val editor = prefs(context).edit().putString(TICKS, ticks.toString())
        payload(context)?.let { data ->
            data.optJSONArray("todos")?.let { todos ->
                val kept = org.json.JSONArray()
                (0 until todos.length()).map { todos.getJSONObject(it) }
                    .filterNot { isTicked(it, dropped) }
                    .forEach { kept.put(it) }
                editor.putString(KEY, data.put("todos", kept).toString())
            }
        }
        editor.apply()
        redraw(context)
    }

    /** A task rescheduled since the tick has a new row, which stays. */
    private fun isTicked(row: JSONObject, ticks: Map<String, JSONObject>): Boolean {
        val id = row.getString("id")
        val tick = ticks[
            if (row.getBoolean("series")) "$id|${row.getString("date")}" else id
        ] ?: return false
        return listOf("date", "minutes").all { row.opt(it) == tick.opt(it) }
    }

    fun load(context: Context): List<Item>? {
        val data = payload(context) ?: return null
        val ticked = ticked(context)
        return try {
            val items = data.getJSONArray("items")
            (0 until items.length()).map {
                val item = items.getJSONObject(it)
                Item(
                    item.optString("id"),
                    item.getString("date"),
                    if (item.isNull("minutes")) null else item.getInt("minutes"),
                    item.getString("title"),
                    item.getInt("level"),
                    item.optBoolean("expires"),
                )
            }.filterNot { it.id in ticked || "${it.id}|${it.date}" in ticked }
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
    fun whenText(context: Context, date: String, minutes: Int?, today: Calendar): String {
        val day = Calendar.getInstance().apply {
            time = SimpleDateFormat("yyyy-MM-dd", Locale.US).parse(date)!!
        }
        val parts = mutableListOf(
            if (date == iso(today)) context.getString(R.string.widget_today)
            else format("EEEdMMM", day),
        )
        minutes?.let {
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
        create: Boolean = false,
        date: String? = null,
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
        if (create) intent.putExtra(EXTRA_CREATE, true)
        if (date != null) intent.putExtra(EXTRA_DATE, date)
        return PendingIntent.getActivity(
            context,
            requestCode,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
    }
}
