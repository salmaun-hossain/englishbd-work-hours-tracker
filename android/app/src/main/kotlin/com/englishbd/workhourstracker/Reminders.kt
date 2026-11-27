package com.englishbd.workhourstracker

import android.Manifest
import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import java.util.Calendar

object Reminders {
    val titles = mapOf(
        1 to "Clock in reminder", 2 to "Clock out reminder", 3 to "Break reminder",
        4 to "Long work session reminder", 5 to "Daily summary reminder", 6 to "Weekly timesheet reminder",
    )

    private fun prefs(context: Context) = context.getSharedPreferences("reminders", Context.MODE_PRIVATE)
    private fun key(id: Int) = "reminder_$id"

    fun configured(context: Context): Map<String, Int> =
        titles.keys.associate { id -> id.toString() to prefs(context).getInt(key(id), -1) }

    fun set(context: Context, id: Int, minutes: Int) {
        require(id in titles && minutes in -1..1439 && (id != 4 || minutes == -1 || minutes in 30..720))
        prefs(context).edit().putInt(key(id), minutes).apply()
        schedule(context, id)
    }

    fun syncShift(context: Context, start: Long?) {
        val prefs = prefs(context)
        val previous = prefs.getLong("active_shift", -1)
        val value = start ?: -1
        if (previous == value) return
        prefs.edit().putLong("active_shift", value).remove("long_delivered").apply()
        schedule(context, 4)
    }

    fun schedule(context: Context, id: Int) {
        val manager = context.getSystemService(AlarmManager::class.java)
        val pending = PendingIntent.getBroadcast(
            context, id, Intent(context, ReminderReceiver::class.java).putExtra("id", id),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        manager.cancel(pending)
        val minutes = prefs(context).getInt(key(id), -1)
        if (minutes < 0) return
        val now = System.currentTimeMillis()
        if (id == 4) {
            val settings = prefs(context)
            val start = settings.getLong("active_shift", -1)
            if (start < 0 || settings.getLong("long_delivered", -1) == start) return
            manager.set(AlarmManager.RTC_WAKEUP, maxOf(now + 1000, start + minutes * 60000L), pending)
            return
        }
        val whenDue = Calendar.getInstance().apply {
            set(Calendar.HOUR_OF_DAY, minutes / 60)
            set(Calendar.MINUTE, minutes % 60)
            set(Calendar.SECOND, 0)
            set(Calendar.MILLISECOND, 0)
            if (id == 6) {
                while (get(Calendar.DAY_OF_WEEK) != Calendar.SUNDAY || timeInMillis <= now) {
                    add(Calendar.DATE, 1)
                }
            } else if (timeInMillis <= now) {
                add(Calendar.DATE, 1)
            }
        }
        manager.set(AlarmManager.RTC_WAKEUP, whenDue.timeInMillis, pending)
    }

    fun show(context: Context, id: Int) {
        val title = titles[id] ?: return
        if (prefs(context).getInt(key(id), -1) < 0) return
        if (id == 4) {
            val start = prefs(context).getLong("active_shift", -1)
            if (start < 0 || prefs(context).getLong("long_delivered", -1) == start) return
            prefs(context).edit().putLong("long_delivered", start).apply()
        } else {
            schedule(context, id)
        }
        if (Build.VERSION.SDK_INT >= 33 &&
            context.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED
        ) return
        val manager = context.getSystemService(NotificationManager::class.java)
        if (!manager.areNotificationsEnabled()) return
        if (Build.VERSION.SDK_INT >= 26) {
            manager.createNotificationChannel(NotificationChannel("work_reminders", "Work reminders", NotificationManager.IMPORTANCE_DEFAULT))
        }
        val openApp = PendingIntent.getActivity(context, 0, Intent(context, MainActivity::class.java),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
        @Suppress("DEPRECATION")
        val builder = if (Build.VERSION.SDK_INT >= 26) Notification.Builder(context, "work_reminders")
            else Notification.Builder(context)
        manager.notify(id, builder.setContentTitle(title).setContentText("Open Work Hours Tracker.")
            .setSmallIcon(android.R.drawable.ic_popup_reminder).setContentIntent(openApp).setAutoCancel(true).build())
    }
}

class ReminderReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        when (intent.action) {
            Intent.ACTION_BOOT_COMPLETED, Intent.ACTION_TIME_CHANGED, Intent.ACTION_TIMEZONE_CHANGED ->
                Reminders.titles.keys.forEach { Reminders.schedule(context, it) }
            else -> Reminders.show(context, intent.getIntExtra("id", -1))
        }
    }
}
