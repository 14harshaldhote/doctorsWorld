package doctorsworld.phone;

import android.app.Activity;
import android.app.AlarmManager;
import android.app.Notification;
import android.app.NotificationChannel;
import android.app.NotificationManager;
import android.app.PendingIntent;
import android.content.Context;
import android.content.Intent;
import android.content.SharedPreferences;
import android.content.pm.PackageManager;
import android.os.Build;

/**
 * The game's reminders, shown by the phone itself. Nothing is sent anywhere.
 * The game (ReminderBackend) hands over the same plan as to an iPhone:
 *
 * <pre>
 * DW1
 * ask                                          (optional: ask for permission)
 * R [tab] id [tab] unix time [tab] title [tab] body
 * </pre>
 *
 * Every new plan replaces all that is pending. The phone forgets its alarms
 * when it is switched off, so the plan is kept and set again (Reminder).
 */
final class Reminders {
	static final String SHOW = "doctorsworld.phone.REMIND";
	static final String PERMISSION = "android.permission.POST_NOTIFICATIONS";
	static final int ASKED = 7301;
	private static final String CHANNEL = "reminders";
	private static final String KEPT = "dw_reminders";
	private static final int MOST = 8;

	private Reminders() {
	}

	private static SharedPreferences kept(Context context) {
		return context.getSharedPreferences(KEPT, Context.MODE_PRIVATE);
	}

	/** "granted", "denied" or "undetermined". */
	static String status(Context context) {
		NotificationManager manager = (NotificationManager) context.getSystemService(Context.NOTIFICATION_SERVICE);
		if (Build.VERSION.SDK_INT >= 33 && context.checkSelfPermission(PERMISSION) != PackageManager.PERMISSION_GRANTED) {
			return kept(context).getBoolean("asked", false) ? "denied" : "undetermined";
		}
		return Build.VERSION.SDK_INT < 24 || manager.areNotificationsEnabled() ? "granted" : "denied";
	}

	/** Takes a new plan. True when the player has to be asked first (ask). */
	static boolean plan(Context context, String plan) {
		if (!plan.startsWith("DW1")) {
			return false;
		}
		kept(context).edit().putString("plan", plan).apply();
		((NotificationManager) context.getSystemService(Context.NOTIFICATION_SERVICE)).cancelAll();
		set(context);
		return plan.startsWith("DW1\nask") && status(context).equals("undetermined");
	}

	static void ask(Activity activity) {
		if (Build.VERSION.SDK_INT >= 33) {
			kept(activity).edit().putBoolean("asked", true).apply();
			activity.requestPermissions(new String[] { PERMISSION }, ASKED);
		}
	}

	/** Sets the kept plan's alarms, instead of any that are pending. */
	static void set(Context context) {
		AlarmManager alarms = (AlarmManager) context.getSystemService(Context.ALARM_SERVICE);
		for (int index = 0; index < MOST; index++) {
			alarms.cancel(alarm(context, index, null));
		}
		long now = System.currentTimeMillis();
		int index = 0;
		for (String line : kept(context).getString("plan", "").split("\n")) {
			String[] fields = line.split("\t");
			if (fields.length != 5 || !fields[0].equals("R") || index >= MOST) {
				continue;
			}
			long when;
			try {
				when = (long) (Double.parseDouble(fields[2]) * 1000.0);
			} catch (NumberFormatException error) {
				continue;
			}
			if (when - now >= 60000L) {
				// About then is good enough, and lets the phone sleep.
				alarms.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, when, alarm(context, index++, fields));
			}
		}
	}

	private static PendingIntent alarm(Context context, int index, String[] fields) {
		Intent intent = new Intent(context, Reminder.class).setAction(SHOW);
		if (fields != null) {
			intent.putExtra("id", fields[1]).putExtra("title", fields[3]).putExtra("body", fields[4]);
		}
		return PendingIntent.getBroadcast(context, index, intent, PendingIntent.FLAG_UPDATE_CURRENT | PendingIntent.FLAG_IMMUTABLE);
	}

	static void show(Context context, String id, String title, String body) {
		if (id == null || !status(context).equals("granted")) {
			return;
		}
		NotificationManager manager = (NotificationManager) context.getSystemService(Context.NOTIFICATION_SERVICE);
		Notification.Builder note;
		if (Build.VERSION.SDK_INT >= 26) {
			manager.createNotificationChannel(new NotificationChannel(CHANNEL, "Reminders", NotificationManager.IMPORTANCE_DEFAULT));
			note = new Notification.Builder(context, CHANNEL);
		} else {
			note = new Notification.Builder(context).setDefaults(Notification.DEFAULT_SOUND);
		}
		// The heartbeat alone: Android only looks at a small icon's shape.
		int icon = context.getResources().getIdentifier("icon_monochrome", "mipmap", context.getPackageName());
		Intent open = context.getPackageManager().getLaunchIntentForPackage(context.getPackageName());
		note.setSmallIcon(icon != 0 ? icon : context.getApplicationInfo().icon).setContentTitle(title).setContentText(body)
				.setStyle(new Notification.BigTextStyle().bigText(body)).setAutoCancel(true).setColor(0xFF12868C);
		if (open != null) {
			note.setContentIntent(PendingIntent.getActivity(context, 0, open, PendingIntent.FLAG_UPDATE_CURRENT | PendingIntent.FLAG_IMMUTABLE));
		}
		manager.notify(id, 1, note.build());
	}
}
