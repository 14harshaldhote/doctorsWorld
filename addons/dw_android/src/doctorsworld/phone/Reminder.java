package doctorsworld.phone;

import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;

/** Called by the phone when a reminder is due, and after it was switched on or the game updated: the alarms are gone then. */
public final class Reminder extends BroadcastReceiver {
	@Override
	public void onReceive(Context context, Intent intent) {
		if (Reminders.SHOW.equals(intent.getAction())) {
			Reminders.show(context, intent.getStringExtra("id"), intent.getStringExtra("title"), intent.getStringExtra("body"));
		} else if (Intent.ACTION_BOOT_COMPLETED.equals(intent.getAction()) || Intent.ACTION_MY_PACKAGE_REPLACED.equals(intent.getAction())) {
			Reminders.set(context);
		}
	}
}
