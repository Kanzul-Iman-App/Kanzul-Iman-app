package com.kanzuliman.holy_quran

import android.app.AlarmManager
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.graphics.Color
import android.os.Build
import android.text.format.DateFormat
import android.view.View
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetProvider
import org.json.JSONObject
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Date
import java.util.Locale
import java.util.SimpleTimeZone
import java.util.TimeZone

/**
 * Home-screen widget: city, next prayer and the five times of its day.
 *
 * The app (PrayerWidgetService.dart) saves 30 days of times as JSON under
 * "pw_data"; the next prayer is picked here from the current time, so the
 * widget stays right without the app running. A one-off alarm refreshes it
 * at the next prayer time (or midnight in the city's zone, if sooner);
 * updatePeriodMillis (30 min) is the safety net.
 */
class PrayerWidgetProvider : HomeWidgetProvider() {

  private data class Slot(val key: String, val label: String, val time: Long)

  /** [offsetMin]: the city's UTC offset that day, in minutes (null in old payloads). */
  private data class Day(
      val date: String,
      val weekday: String,
      val hijri: String,
      val offsetMin: Int?,
      val slots: List<Slot>,
  )

  override fun onReceive(context: Context, intent: Intent) {
    when (intent.action) {
      Intent.ACTION_TIME_CHANGED, Intent.ACTION_TIMEZONE_CHANGED -> {
        val manager = AppWidgetManager.getInstance(context)
        val ids = manager.getAppWidgetIds(ComponentName(context, PrayerWidgetProvider::class.java))
        if (ids.isNotEmpty()) onUpdate(context, manager, ids)
      }
      else -> super.onReceive(context, intent)
    }
  }

  override fun onUpdate(
      context: Context,
      appWidgetManager: AppWidgetManager,
      appWidgetIds: IntArray,
      widgetData: SharedPreferences,
  ) {
    val now = System.currentTimeMillis()
    var nextRefresh: Long? = null
    for (id in appWidgetIds) {
      val views = RemoteViews(context.packageName, R.layout.prayer_widget)
      val launch = HomeWidgetLaunchIntent.getActivity(context, MainActivity::class.java)
      views.setOnClickPendingIntent(R.id.pw_root, launch)
      nextRefresh = try {
        render(context, views, widgetData, now)
      } catch (e: Exception) {
        showMessage(views, "Prayer Times", "Open the app to refresh the times")
        null
      }
      appWidgetManager.updateAppWidget(id, views)
    }
    if (appWidgetIds.isNotEmpty()) scheduleRefresh(context, nextRefresh)
  }

  override fun onDisabled(context: Context) {
    super.onDisabled(context)
    val alarm = context.getSystemService(Context.ALARM_SERVICE) as? AlarmManager ?: return
    alarm.cancel(refreshIntent(context))
  }

  /** Fills [views]; returns when the widget should next be refreshed. */
  private fun render(context: Context, views: RemoteViews, data: SharedPreferences, now: Long): Long? {
    val raw = data.getString("pw_data", null)
    if (raw.isNullOrEmpty()) {
      showMessage(views, "Prayer Times", "Open the app and choose your city")
      return null
    }
    val json = JSONObject(raw)
    val tzId = json.optString("tz", "UTC")
    val sysZone = TimeZone.getTimeZone(tzId)
    // getTimeZone() silently returns GMT for ids this phone does not know
    // (older Android, newer ids such as Europe/Kyiv).
    val zoneKnown = !(sysZone.id == "GMT" && tzId != "GMT")
    val cityName = json.optString("name", json.optString("city", ""))
    val daysJson = json.getJSONArray("days")
    val days = ArrayList<Day>()
    for (i in 0 until daysJson.length()) {
      val d = daysJson.getJSONObject(i)
      val arr = d.getJSONArray("times")
      val slots = ArrayList<Slot>()
      for (j in 0 until arr.length()) {
        val t = arr.getJSONObject(j)
        val key = t.getString("k")
        slots.add(Slot(key, t.optString("l", key), t.getLong("t")))
      }
      val offset = if (d.has("off")) d.optInt("off") else null
      days.add(Day(d.getString("date"), d.optString("weekday", ""), d.optString("hijri", ""), offset, slots))
    }

    // The first time still ahead, and the day it belongs to.
    var nextDay: Day? = null
    var next: Slot? = null
    loop@ for (d in days) {
      for (s in d.slots) {
        if (s.time > now) {
          nextDay = d
          next = s
          break@loop
        }
      }
    }
    if (nextDay == null || next == null) {
      views.setTextViewText(R.id.pw_city, cityName)
      showMessage(views, cityName, "Open the app to refresh the times")
      return null
    }

    // Unknown id: a fixed zone from the day's offset sent by the app.
    val offsetMin: Int? = nextDay.offsetMin
    val zone: TimeZone = if (!zoneKnown && offsetMin != null) {
      SimpleTimeZone(offsetMin * 60 * 1000, tzId)
    } else {
      sysZone
    }
    val pattern = if (DateFormat.is24HourFormat(context)) "HH:mm" else "h:mm a"
    val fmt = SimpleDateFormat(pattern, Locale.getDefault()).apply { timeZone = zone }
    val dayFmt = SimpleDateFormat("yyyy-MM-dd", Locale.US).apply { timeZone = zone }
    val today = dayFmt.format(Date(now))
    val tomorrow = dayFmt.format(Date(now + 24L * 60 * 60 * 1000))

    views.setViewVisibility(R.id.pw_times, View.VISIBLE)
    views.setViewVisibility(R.id.pw_message, View.GONE)
    views.setTextViewText(R.id.pw_city, cityName)
    val dayLabel = when (nextDay.date) {
      today -> "Today"
      tomorrow -> "Tomorrow"
      else -> nextDay.weekday
    }
    views.setTextViewText(
        R.id.pw_date,
        if (nextDay.hijri.isEmpty()) dayLabel else "$dayLabel · ${nextDay.hijri}",
    )
    views.setTextViewText(R.id.pw_next_name, next.label)
    views.setTextViewText(R.id.pw_next_time, fmt.format(Date(next.time)))

    val cells = listOf(
        Triple(R.id.pw_cell_0, R.id.pw_label_0, R.id.pw_time_0),
        Triple(R.id.pw_cell_1, R.id.pw_label_1, R.id.pw_time_1),
        Triple(R.id.pw_cell_2, R.id.pw_label_2, R.id.pw_time_2),
        Triple(R.id.pw_cell_3, R.id.pw_label_3, R.id.pw_time_3),
        Triple(R.id.pw_cell_4, R.id.pw_label_4, R.id.pw_time_4),
    )
    val gold = GOLD
    val text = TEXT
    val dim = TEXT_DIM
    for ((i, ids) in cells.withIndex()) {
      val s = nextDay.slots.getOrNull(i)
      if (s == null) {
        views.setViewVisibility(ids.first, View.GONE)
        continue
      }
      views.setViewVisibility(ids.first, View.VISIBLE)
      val isNext = s.key == next.key && s.time == next.time
      views.setTextViewText(ids.second, s.label)
      views.setTextViewText(ids.third, fmt.format(Date(s.time)))
      views.setInt(ids.first, "setBackgroundResource",
          if (isNext) R.drawable.prayer_widget_highlight else 0)
      views.setTextColor(ids.second, if (isNext) gold else dim)
      views.setTextColor(ids.third, if (isNext) gold else text)
    }

    // Refresh at the next prayer, or at midnight in the city if sooner.
    val midnight = Calendar.getInstance(zone).apply {
      timeInMillis = now
      add(Calendar.DAY_OF_YEAR, 1)
      set(Calendar.HOUR_OF_DAY, 0)
      set(Calendar.MINUTE, 0)
      set(Calendar.SECOND, 5)
      set(Calendar.MILLISECOND, 0)
    }.timeInMillis
    return minOf(next.time + 1000, midnight)
  }

  private fun showMessage(views: RemoteViews, title: String, message: String) {
    views.setTextViewText(R.id.pw_city, title)
    views.setTextViewText(R.id.pw_date, "")
    views.setTextViewText(R.id.pw_next_name, "")
    views.setTextViewText(R.id.pw_next_time, "")
    views.setTextViewText(R.id.pw_message, message)
    views.setViewVisibility(R.id.pw_message, View.VISIBLE)
    views.setViewVisibility(R.id.pw_times, View.GONE)
  }

  private fun refreshIntent(context: Context): PendingIntent {
    val manager = AppWidgetManager.getInstance(context)
    val ids = manager.getAppWidgetIds(ComponentName(context, PrayerWidgetProvider::class.java))
    val intent = Intent(context, PrayerWidgetProvider::class.java).apply {
      action = AppWidgetManager.ACTION_APPWIDGET_UPDATE
      putExtra(AppWidgetManager.EXTRA_APPWIDGET_IDS, ids)
    }
    var flags = PendingIntent.FLAG_UPDATE_CURRENT
    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) flags = flags or PendingIntent.FLAG_IMMUTABLE
    return PendingIntent.getBroadcast(context, REFRESH_REQUEST_CODE, intent, flags)
  }

  /** One inexact, non-waking alarm (no exact-alarm permission needed). */
  private fun scheduleRefresh(context: Context, at: Long?) {
    val alarm = context.getSystemService(Context.ALARM_SERVICE) as? AlarmManager ?: return
    val pending = refreshIntent(context)
    alarm.cancel(pending)
    if (at == null) return
    try {
      alarm.set(AlarmManager.RTC, at, pending)
    } catch (e: Exception) {
      // Too many alarms or similar: the 30-minute update still applies.
    }
  }

  companion object {
    private const val REFRESH_REQUEST_CODE = 7301

    // Keep in step with res/values/prayer_widget_colors.xml.
    private val GOLD = Color.parseColor("#F2C75C")
    private val TEXT = Color.parseColor("#FFFFFF")
    private val TEXT_DIM = Color.parseColor("#C9D6EE")
  }
}
