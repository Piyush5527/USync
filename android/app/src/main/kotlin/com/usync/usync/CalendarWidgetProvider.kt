package com.usync.usync

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.os.Bundle
import android.text.SpannableStringBuilder
import android.text.Spanned
import android.text.format.DateFormat
import android.text.style.ForegroundColorSpan
import android.view.View
import android.widget.RemoteViews
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Locale
import org.json.JSONObject

/** A month with priority dots and the next events, drawn from data the app saved. */
class CalendarWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        ids.forEach { render(context, manager, it) }
    }

    override fun onAppWidgetOptionsChanged(
        context: Context,
        manager: AppWidgetManager,
        id: Int,
        options: Bundle,
    ) = render(context, manager, id)

    companion object {
        private const val PREFS = "usync_widget"
        private const val KEY = "data"

        /** Null removes the data, for example on sign-out. */
        fun save(context: Context, payload: String?) {
            val editor = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit()
            if (payload == null) editor.remove(KEY) else editor.putString(KEY, payload)
            editor.apply()

            val manager = AppWidgetManager.getInstance(context)
            val component = ComponentName(context, CalendarWidgetProvider::class.java)
            manager.getAppWidgetIds(component).forEach { render(context, manager, it) }
        }

        private data class Item(
            val date: String,
            val minutes: Int?,
            val title: String,
            val level: Int,
        )

        /** Null when there is no data, so nobody is signed in. */
        private fun load(context: Context): List<Item>? {
            val raw = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
                .getString(KEY, null) ?: return null
            return try {
                val items = JSONObject(raw).getJSONArray("items")
                (0 until items.length()).map {
                    val item = items.getJSONObject(it)
                    Item(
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

        private fun colorOf(context: Context, level: Int): Int = context.getColor(
            when (level) {
                0 -> R.color.widget_primary
                1 -> R.color.widget_priority_normal
                2 -> R.color.widget_priority_high
                else -> R.color.widget_priority_very_high
            },
        )

        private fun iso(day: Calendar): String = String.format(
            Locale.US, "%04d-%02d-%02d",
            day.get(Calendar.YEAR), day.get(Calendar.MONTH) + 1, day.get(Calendar.DAY_OF_MONTH),
        )

        private fun format(pattern: String, day: Calendar): String =
            SimpleDateFormat(
                DateFormat.getBestDateTimePattern(Locale.getDefault(), pattern),
                Locale.getDefault(),
            ).format(day.time)

        private fun render(context: Context, manager: AppWidgetManager, id: Int) {
            val views = RemoteViews(context.packageName, R.layout.widget_calendar)
            val items = load(context)
            val today = Calendar.getInstance()

            views.setTextViewText(R.id.widget_month, format("MMMMyyyy", today))
            drawMonth(context, views, today, items.orEmpty())
            drawNext(context, views, today, items, rows(manager, id))

            val open = PendingIntent.getActivity(
                context,
                0,
                Intent(context, MainActivity::class.java)
                    .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP),
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )
            views.setOnClickPendingIntent(R.id.widget_root, open)
            manager.updateAppWidget(id, views)
        }

        /** How many events fit under the month, from the widget's height. */
        private fun rows(manager: AppWidgetManager, id: Int): Int {
            val height = manager.getAppWidgetOptions(id)
                .getInt(AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT, 0)
            return if (height == 0) 3 else ((height - 240) / 36).coerceIn(0, 8)
        }

        private fun drawMonth(
            context: Context,
            views: RemoteViews,
            today: Calendar,
            items: List<Item>,
        ) {
            val levels = items.groupBy({ it.date }, { it.level })
            val day = (today.clone() as Calendar).apply { set(Calendar.DAY_OF_MONTH, 1) }
            val leading = (day.get(Calendar.DAY_OF_WEEK) - day.firstDayOfWeek + 7) % 7
            val length = day.getActualMaximum(Calendar.DAY_OF_MONTH)
            day.add(Calendar.DAY_OF_MONTH, -leading)

            views.removeAllViews(R.id.widget_weeks)
            val header = RemoteViews(context.packageName, R.layout.widget_week)
            val weekday = day.clone() as Calendar
            val narrow = SimpleDateFormat("EEEEE", Locale.getDefault())
            repeat(7) {
                val cell = RemoteViews(context.packageName, R.layout.widget_weekday)
                cell.setTextViewText(R.id.widget_weekday_name, narrow.format(weekday.time))
                header.addView(R.id.widget_week_row, cell)
                weekday.add(Calendar.DAY_OF_MONTH, 1)
            }
            views.addView(R.id.widget_weeks, header)

            val month = today.get(Calendar.MONTH)
            repeat((leading + length + 6) / 7) {
                val week = RemoteViews(context.packageName, R.layout.widget_week)
                repeat(7) {
                    val cell = RemoteViews(context.packageName, R.layout.widget_day)
                    if (day.get(Calendar.MONTH) == month) {
                        val number = day.get(Calendar.DAY_OF_MONTH)
                        cell.setTextViewText(R.id.widget_day_number, number.toString())
                        if (number == today.get(Calendar.DAY_OF_MONTH)) {
                            cell.setInt(
                                R.id.widget_day_number,
                                "setBackgroundResource",
                                R.drawable.widget_today,
                            )
                        }
                        val dots = SpannableStringBuilder()
                        levels[iso(day)].orEmpty().sortedDescending().take(3).forEach { level ->
                            dots.append("●")
                            dots.setSpan(
                                ForegroundColorSpan(colorOf(context, level)),
                                dots.length - 1,
                                dots.length,
                                Spanned.SPAN_EXCLUSIVE_EXCLUSIVE,
                            )
                        }
                        cell.setTextViewText(R.id.widget_day_dots, dots)
                    }
                    week.addView(R.id.widget_week_row, cell)
                    day.add(Calendar.DAY_OF_MONTH, 1)
                }
                views.addView(R.id.widget_weeks, week)
            }
        }

        private fun drawNext(
            context: Context,
            views: RemoteViews,
            today: Calendar,
            items: List<Item>?,
            rows: Int,
        ) {
            views.removeAllViews(R.id.widget_events)
            val now = today.get(Calendar.HOUR_OF_DAY) * 60 + today.get(Calendar.MINUTE)
            val date = iso(today)
            val next = items.orEmpty()
                .filter { it.date > date || (it.date == date && (it.minutes ?: now) >= now) }
                .take(rows)

            val message = when {
                items == null -> R.string.widget_signed_out
                next.isEmpty() && rows > 0 -> R.string.widget_empty
                else -> null
            }
            views.setViewVisibility(R.id.widget_message, if (message == null) View.GONE else View.VISIBLE)
            if (message != null) views.setTextViewText(R.id.widget_message, context.getString(message))

            val parser = SimpleDateFormat("yyyy-MM-dd", Locale.US)
            val times = DateFormat.getTimeFormat(context)
            for (item in next) {
                val row = RemoteViews(context.packageName, R.layout.widget_event)
                val day = Calendar.getInstance().apply { time = parser.parse(item.date)!! }
                val parts = mutableListOf(
                    if (item.date == date) context.getString(R.string.widget_today)
                    else format("EEEdMMM", day),
                )
                item.minutes?.let {
                    day.set(Calendar.HOUR_OF_DAY, it / 60)
                    day.set(Calendar.MINUTE, it % 60)
                    parts.add(times.format(day.time))
                }
                // Priority is written out too, never colour alone.
                when (item.level) {
                    2 -> parts.add(context.getString(R.string.widget_high))
                    3 -> parts.add(context.getString(R.string.widget_very_high))
                }
                row.setTextViewText(R.id.widget_event_title, item.title)
                row.setTextViewText(R.id.widget_event_detail, parts.joinToString(" · "))
                row.setTextColor(R.id.widget_event_mark, colorOf(context, item.level))
                views.addView(R.id.widget_events, row)
            }
        }
    }
}
