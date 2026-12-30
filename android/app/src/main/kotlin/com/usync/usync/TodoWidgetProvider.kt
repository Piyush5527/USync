package com.usync.usync

import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Bundle
import android.view.View
import android.widget.RemoteViews
import java.util.Calendar

/** To-dos and today's tasks, ticked off without opening the app. */
class TodoWidgetProvider : AppWidgetProvider() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action != ACTION_TICK) return super.onReceive(context, intent)
        val tickId = intent.data?.schemeSpecificPart ?: return
        tick(context, tickId)
    }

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
        private const val ACTION_TICK = "com.usync.usync.TICK_TODO"

        /** The receiver behind the Done button on a reminder notification. */
        private const val NOTIFICATIONS = "com.dexterous.flutterlocalnotifications"
        private const val ACTION_RECEIVER = "$NOTIFICATIONS.ActionBroadcastReceiver"

        /** Widget height taken by the header, and by each row, in dp. */
        private const val HEADER = 64
        private const val ROW = 48
        private const val MORE = 20

        private fun tick(context: Context, tickId: String) {
            val todo = WidgetData.loadTodos(context)?.firstOrNull { it.tickId == tickId }
            // Already ticked, or gone since the widget was drawn.
            if (todo == null || !WidgetData.addTick(context, todo)) return
            todo.key?.let { stopReminder(context, it) }
            WidgetData.redraw(context)
        }

        /**
         * Cancels the reminder the same way its own Done button does, in a
         * background isolate, so a ticked task does not ring.
         */
        private fun stopReminder(context: Context, key: String) {
            context.sendBroadcast(
                Intent("$ACTION_RECEIVER.ACTION_TAPPED")
                    .setClassName(context, ACTION_RECEIVER)
                    .putExtra("actionId", "done")
                    .putExtra("payload", key)
                    .putExtra("notificationId", 0),
            )
        }

        fun render(context: Context, manager: AppWidgetManager, id: Int) {
            val options = manager.getAppWidgetOptions(id)
            // The smaller height is the landscape one. Android picks on rotation.
            val landscape = views(
                context,
                options.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT, 0),
            )
            val portrait = views(
                context,
                options.getInt(AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT, 0),
            )
            manager.updateAppWidget(id, RemoteViews(landscape, portrait))
        }

        private fun views(context: Context, height: Int): RemoteViews {
            val views = RemoteViews(context.packageName, R.layout.widget_todos)
            val todos = WidgetData.loadTodos(context)
            val today = Calendar.getInstance()
            val date = WidgetData.iso(today)
            val ticked = WidgetData.ticked(context)
            val open = todos.orEmpty().filter {
                it.tickId !in ticked && when {
                    it.date == null -> true
                    // A missed repeat or meeting does not pile up.
                    it.series || it.expires -> it.date == date
                    else -> it.date <= date
                }
            }
            // Today's tasks, then to-dos, then what is overdue, newest first,
            // so old items do not push new ones off the widget.
            val (late, current) = open.partition { it.date != null && it.date < date }
            val due = current + late.asReversed()
            var capacity = rows(height, 0)
            // The "+N more" line needs room of its own.
            if (due.size > capacity) capacity = rows(height, MORE)
            val shown = due.take(capacity)

            views.removeAllViews(R.id.widget_todo_rows)
            shown.forEachIndexed { index, todo ->
                views.addView(R.id.widget_todo_rows, row(context, todo, index, today))
            }

            val message = when {
                todos == null -> context.getString(R.string.widget_signed_out)
                due.isEmpty() -> context.getString(R.string.widget_no_todos)
                else -> null
            }
            views.setViewVisibility(
                R.id.widget_todo_message,
                if (message == null) View.GONE else View.VISIBLE,
            )
            views.setTextViewText(R.id.widget_todo_message, message.orEmpty())

            val more = due.size - shown.size
            views.setViewVisibility(
                R.id.widget_todo_more,
                if (more > 0) View.VISIBLE else View.GONE,
            )
            views.setTextViewText(
                R.id.widget_todo_more,
                context.getString(R.string.widget_more, more),
            )

            views.setOnClickPendingIntent(R.id.widget_root, WidgetData.openApp(context, 3))
            views.setOnClickPendingIntent(
                R.id.widget_add,
                WidgetData.openApp(context, 4, create = true),
            )
            return views
        }

        private fun row(
            context: Context,
            todo: WidgetData.Todo,
            index: Int,
            today: Calendar,
        ): RemoteViews {
            val row = RemoteViews(context.packageName, R.layout.widget_todo_row)
            row.setTextViewText(R.id.widget_row_title, todo.title)

            val detail = todo.date?.let {
                val overdue = !todo.expires && (
                    it < WidgetData.iso(today) ||
                        (todo.minutes != null &&
                            todo.minutes < WidgetData.minutesNow(today))
                    )
                listOfNotNull(
                    WidgetData.whenText(context, todo.date, todo.minutes, today),
                    if (overdue) context.getString(R.string.widget_overdue) else null,
                ).joinToString(" · ")
            }
            row.setViewVisibility(
                R.id.widget_row_detail,
                if (detail == null) View.GONE else View.VISIBLE,
            )
            row.setTextViewText(R.id.widget_row_detail, detail.orEmpty())
            row.setInt(
                R.id.widget_row_check,
                "setColorFilter",
                WidgetData.colorOf(context, todo.level),
            )
            row.setContentDescription(
                R.id.widget_row_check,
                context.getString(R.string.widget_tick, todo.title),
            )
            row.setOnClickPendingIntent(R.id.widget_row_check, tickIntent(context, todo))
            // One request code per row: each row's intent is replaced as a whole.
            row.setOnClickPendingIntent(
                R.id.widget_row_text,
                WidgetData.openApp(context, 100 + index, todo.id),
            )
            return row
        }

        /** The data makes each row's broadcast its own pending intent. */
        private fun tickIntent(context: Context, todo: WidgetData.Todo) =
            android.app.PendingIntent.getBroadcast(
                context,
                0,
                Intent(context, TodoWidgetProvider::class.java)
                    .setAction(ACTION_TICK)
                    .setData(Uri.fromParts("usync-todo", todo.tickId, null)),
                android.app.PendingIntent.FLAG_UPDATE_CURRENT or
                    android.app.PendingIntent.FLAG_IMMUTABLE,
            )

        private fun rows(height: Int, extra: Int): Int {
            // Some launchers report nothing.
            return if (height == 0) 3 else ((height - HEADER - extra) / ROW).coerceIn(1, 12)
        }
    }
}
