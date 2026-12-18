package com.siz.siz

import android.content.Context
import android.graphics.Color
import org.json.JSONArray
import org.json.JSONException
import org.json.JSONObject
import java.time.LocalDate
import java.time.format.DateTimeParseException
import java.time.format.TextStyle
import java.time.temporal.ChronoUnit
import java.util.Locale

/** One filled or outlined shape of a chore drawing, as SVG path data. */
data class Layer(val path: String, val fill: Int?, val line: Boolean)

data class WidgetChore(
    val name: String,
    val who: String,
    val due: LocalDate,
    val art: List<Layer>,
)

/** What the app last told the widget. See lib/platform/home_widget.dart. */
data class WidgetData(
    val flat: String,
    val base: Int,
    val light: Int,
    val deep: Int,
    val headline: String,
    val amount: String,
    val chores: List<WidgetChore>,
) {
    companion object {
        fun parse(text: String?): WidgetData? {
            if (text == null) return null
            return try {
                val j = JSONObject(text)
                WidgetData(
                    flat = j.getString("flat"),
                    base = Color.parseColor(j.getString("base")),
                    light = Color.parseColor(j.getString("light")),
                    deep = Color.parseColor(j.getString("deep")),
                    headline = j.getString("headline"),
                    amount = j.getString("amount"),
                    chores = j.getJSONArray("chores").objects().map { c ->
                        WidgetChore(
                            name = c.getString("name"),
                            who = c.getString("who"),
                            due = LocalDate.parse(c.getString("due")),
                            art = c.getJSONArray("art").objects().map { l ->
                                Layer(
                                    path = l.getString("d"),
                                    fill = if (l.has("fill")) Color.parseColor(l.getString("fill")) else null,
                                    line = l.getBoolean("line"),
                                )
                            },
                        )
                    },
                )
            } catch (e: JSONException) {
                null
            } catch (e: IllegalArgumentException) {
                null
            } catch (e: DateTimeParseException) {
                null
            }
        }

        private fun JSONArray.objects(): List<JSONObject> = List(length()) { getJSONObject(it) }
    }
}

/** "today", "tomorrow", "Friday", "2 days late". Worked out on the day. */
fun dueWords(due: LocalDate, today: LocalDate): String {
    val n = ChronoUnit.DAYS.between(today, due).toInt()
    return when {
        n == 0 -> "today"
        n == 1 -> "tomorrow"
        n == -1 -> "1 day late"
        n < 0 -> "${-n} days late"
        n < 7 -> due.dayOfWeek.getDisplayName(TextStyle.FULL, Locale.ENGLISH)
        else -> "${due.dayOfMonth} ${due.month.getDisplayName(TextStyle.SHORT, Locale.ENGLISH)}"
    }
}

object WidgetStore {
    private const val PREFS = "siz_widget"
    private const val KEY = "snapshot"

    fun save(context: Context, text: String?) {
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit().apply {
            if (text == null) remove(KEY) else putString(KEY, text)
        }.apply()
    }

    fun load(context: Context): WidgetData? =
        WidgetData.parse(context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).getString(KEY, null))
}
