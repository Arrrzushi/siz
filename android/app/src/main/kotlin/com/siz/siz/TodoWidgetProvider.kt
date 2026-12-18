package com.siz.siz

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.graphics.Typeface
import android.os.Bundle
import android.widget.RemoteViews
import java.time.LocalDate

/** A small fridge door for the home screen: what you owe and the next chores. */
class TodoWidgetProvider : AppWidgetProvider() {

    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        ids.forEach { update(context, manager, it) }
    }

    override fun onAppWidgetOptionsChanged(context: Context, manager: AppWidgetManager, id: Int, options: Bundle) {
        update(context, manager, id)
    }

    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        // Due days are worked out here, so a new clock means a new picture. An
        // ordinary midnight is covered by updatePeriodMillis.
        when (intent.action) {
            Intent.ACTION_TIMEZONE_CHANGED, Intent.ACTION_TIME_CHANGED -> refreshAll(context)
        }
    }

    companion object {
        const val EXTRA_OPEN = "com.siz.siz.OPEN"

        fun refreshAll(context: Context) {
            val manager = AppWidgetManager.getInstance(context)
            manager.getAppWidgetIds(ComponentName(context, TodoWidgetProvider::class.java))
                .forEach { update(context, manager, it) }
        }

        private fun update(context: Context, manager: AppWidgetManager, id: Int) {
            val data = WidgetStore.load(context)
            val today = LocalDate.now()
            val options = manager.getAppWidgetOptions(id)
            val w = options.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH).takeIf { it > 0 } ?: 280
            val h = options.getInt(AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT).takeIf { it > 0 } ?: 190

            val views = RemoteViews(context.packageName, R.layout.todo_widget)
            views.setImageViewBitmap(
                R.id.widget_door,
                FridgePainter(data, fonts(context), today).draw(w, h, context.resources.displayMetrics.density),
            )
            views.setContentDescription(R.id.widget_door, describe(context, data, today))
            views.setOnClickPendingIntent(R.id.widget_door, open(context, null, 0))
            views.setOnClickPendingIntent(R.id.widget_note, open(context, "settle", 1))
            manager.updateAppWidget(id, views)
        }

        private fun open(context: Context, where: String?, code: Int): PendingIntent {
            val intent = Intent(context, MainActivity::class.java)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
            if (where != null) intent.putExtra(EXTRA_OPEN, where)
            return PendingIntent.getActivity(
                context,
                code,
                intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )
        }

        fun describe(context: Context, data: WidgetData?, today: LocalDate): String {
            if (data == null) return context.getString(R.string.widget_empty)
            val chores = data.chores.joinToString(". ") { "${it.name}, ${it.who}, ${dueWords(it.due, today)}" }
            return "${data.flat}. ${data.headline} ${data.amount}. $chores"
        }

        private var cached: WidgetFonts? = null

        /** The same font files the Flutter side bundles. */
        private fun fonts(context: Context): WidgetFonts = cached ?: run {
            fun load(name: String): Typeface? = try {
                Typeface.createFromAsset(context.assets, "flutter_assets/assets/fonts/$name.ttf")
            } catch (e: RuntimeException) {
                null
            }
            WidgetFonts(
                letters = load("BagelFatOne"),
                hand = load("Kalam-Regular"),
                label = load("AnekLatin-700"),
                small = load("AnekLatin-500"),
            ).also { cached = it }
        }
    }
}
