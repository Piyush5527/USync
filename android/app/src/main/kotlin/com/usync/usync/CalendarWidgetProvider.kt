package com.usync.usync

import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.os.Bundle
import android.text.SpannableStringBuilder
import android.text.Spanned
import android.text.style.ForegroundColorSpan
import android.view.View
import android.widget.RemoteViews
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Locale

/** A large month with priority dots; a tall widget also lists what is next. */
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
        fun render(context: Context, manager: AppWidgetManager, id: Int) {
            val views = RemoteViews(context.packageName, R.layout.widget_calendar)
            val items = WidgetData.load(context)
            val today = Calendar.getInstance()

            views.setTextViewText(R.id.widget_month, WidgetData.format("MMMMyyyy", today))
            drawMonth(context, views, today, items.orEmpty())
            drawNext(context, views, today, items, rows(manager, id))
            views.setOnClickPendingIntent(R.id.widget_root, WidgetData.openApp(context, 0))
            manager.updateAppWidget(id, views)
        }

        /** Events only take the height a comfortable month does not need. */
        private fun rows(manager: AppWidgetManager, id: Int): Int {
            val height = manager.getAppWidgetOptions(id)
                .getInt(AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT, 0)
            return ((height - 380) / 36).coerceIn(0, 6)
        }

        private fun drawMonth(
            context: Context,
            views: RemoteViews,
            today: Calendar,
            items: List<WidgetData.Item>,
        ) {
            val levels = items.groupBy({ it.date }, { it.level })
            val day = (today.clone() as Calendar).apply { set(Calendar.DAY_OF_MONTH, 1) }
            val leading = (day.get(Calendar.DAY_OF_WEEK) - day.firstDayOfWeek + 7) % 7
            val length = day.getActualMaximum(Calendar.DAY_OF_MONTH)
            day.add(Calendar.DAY_OF_MONTH, -leading)

            views.removeAllViews(R.id.widget_weeks)
            val header = RemoteViews(context.packageName, R.layout.widget_week)
            val weekday = day.clone() as Calendar
            val short = SimpleDateFormat("EEE", Locale.getDefault())
            repeat(7) {
                val cell = RemoteViews(context.packageName, R.layout.widget_weekday)
                cell.setTextViewText(R.id.widget_weekday_name, short.format(weekday.time))
                header.addView(R.id.widget_week_row, cell)
                weekday.add(Calendar.DAY_OF_MONTH, 1)
            }
            views.addView(R.id.widget_weeks, header)

            val month = today.get(Calendar.MONTH)
            repeat((leading + length + 6) / 7) {
                // Weeks share the height that is left.
                val week = RemoteViews(context.packageName, R.layout.widget_week_fill)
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
                        levels[WidgetData.iso(day)].orEmpty()
                            .sortedDescending().take(3).forEach { level ->
                                dots.append("●")
                                dots.setSpan(
                                    ForegroundColorSpan(WidgetData.colorOf(context, level)),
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
            items: List<WidgetData.Item>?,
            rows: Int,
        ) {
            views.removeAllViews(R.id.widget_events)
            val now = WidgetData.minutesNow(today)
            val date = WidgetData.iso(today)
            val next = items.orEmpty()
                .filter { it.date > date || (it.date == date && (it.minutes ?: now) >= now) }
                .take(rows)

            views.setViewVisibility(
                R.id.widget_message,
                if (items == null) View.VISIBLE else View.GONE,
            )
            if (items == null) {
                views.setTextViewText(
                    R.id.widget_message,
                    context.getString(R.string.widget_signed_out),
                )
            }

            for (item in next) {
                val row = RemoteViews(context.packageName, R.layout.widget_event)
                val detail = mutableListOf(WidgetData.whenText(context, item.date, item.minutes, today))
                // Priority is written out too, never colour alone.
                when (item.level) {
                    2 -> detail.add(context.getString(R.string.widget_high))
                    3 -> detail.add(context.getString(R.string.widget_very_high))
                }
                row.setTextViewText(R.id.widget_event_title, item.title)
                row.setTextViewText(R.id.widget_event_detail, detail.joinToString(" · "))
                row.setTextColor(R.id.widget_event_mark, WidgetData.colorOf(context, item.level))
                views.addView(R.id.widget_events, row)
            }
        }
    }
}
