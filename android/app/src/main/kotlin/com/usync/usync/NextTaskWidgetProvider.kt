package com.usync.usync

import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.view.View
import android.widget.RemoteViews
import java.util.Calendar

/** Only the next unfinished task, with a Done button. */
class NextTaskWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        ids.forEach { render(context, manager, it) }
    }

    companion object {
        fun render(context: Context, manager: AppWidgetManager, id: Int) {
            val views = RemoteViews(context.packageName, R.layout.widget_next)
            val items = WidgetData.load(context)
            val today = Calendar.getInstance()
            val date = WidgetData.iso(today)
            // Tasks only (occasions are level 0), from today on. A Google
            // meeting that has started is over, not waiting.
            val task = items.orEmpty().firstOrNull {
                val over = it.expires && it.date == date && it.minutes != null &&
                    it.minutes < WidgetData.minutesNow(today)
                it.level > 0 && it.date >= date && !over
            }

            val shown = if (task == null) View.GONE else View.VISIBLE
            views.setViewVisibility(R.id.widget_next_detail_row, shown)
            views.setViewVisibility(R.id.widget_done, shown)

            if (task == null) {
                views.setTextViewText(
                    R.id.widget_next_title,
                    context.getString(
                        if (items == null) R.string.widget_signed_out
                        else R.string.widget_no_tasks,
                    ),
                )
                views.setOnClickPendingIntent(R.id.widget_root, WidgetData.openApp(context, 1))
            } else {
                val overdue = task.date == date && task.minutes != null &&
                    task.minutes < WidgetData.minutesNow(today)
                val detail = listOfNotNull(
                    context.getString(
                        when (task.level) {
                            2 -> R.string.widget_high
                            3 -> R.string.widget_very_high
                            else -> R.string.widget_normal
                        },
                    ),
                    WidgetData.whenText(context, task.date, task.minutes, today),
                    if (overdue) context.getString(R.string.widget_overdue) else null,
                )
                views.setTextViewText(R.id.widget_next_title, task.title)
                views.setTextViewText(R.id.widget_next_detail, detail.joinToString(" · "))
                views.setTextColor(R.id.widget_next_mark, WidgetData.colorOf(context, task.level))
                views.setOnClickPendingIntent(
                    R.id.widget_root,
                    WidgetData.openApp(context, 1, task.id),
                )
                views.setOnClickPendingIntent(
                    R.id.widget_done,
                    WidgetData.openApp(
                        context,
                        2,
                        task.id,
                        complete = true,
                        date = task.date,
                    ),
                )
            }
            manager.updateAppWidget(id, views)
        }
    }
}
