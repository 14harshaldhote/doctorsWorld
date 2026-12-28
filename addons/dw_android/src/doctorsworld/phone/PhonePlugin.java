package doctorsworld.phone;

import android.app.Activity;
import android.content.Context;
import android.content.pm.PackageManager;
import org.godotengine.godot.Godot;
import org.godotengine.godot.plugin.GodotPlugin;
import org.godotengine.godot.plugin.UsedByGodot;

/**
 * The parts of Doctors World that only the phone itself can do: reminders,
 * what the hand feels, and the camera with the phone's place in the room.
 * The game talks to it in the same words as to the iPhone's parts (PhoneSide
 * in game/core/phone_side.gd): it tells something under a name, and reads
 * what is told under another. Nothing leaves the phone.
 */
public final class PhonePlugin extends GodotPlugin {
	private Buzz buzz;
	private Sight camera;

	public PhonePlugin(Godot godot) {
		super(godot);
	}

	@Override
	public String getPluginName() {
		return "DoctorsWorldPhone";
	}

	private Context context() {
		return getActivity().getApplicationContext();
	}

	private synchronized Buzz buzz() {
		if (buzz == null) {
			buzz = new Buzz(context());
		}
		return buzz;
	}

	private synchronized Sight camera() {
		if (camera == null) {
			camera = new Sight(this);
		}
		return camera;
	}

	Activity activity() {
		return getActivity();
	}

	@UsedByGodot
	public void tell(String what, final String order) {
		switch (what) {
			case "DW_FEEL":
				buzz().obey(order);
				break;
			case "DW_REMINDERS":
				if (Reminders.plan(context(), order)) {
					getActivity().runOnUiThread(() -> Reminders.ask(getActivity()));
				}
				break;
			case "DW_TABLE":
				camera().obey(order);
				break;
			default:
		}
	}

	@UsedByGodot
	public String told(String what) {
		switch (what) {
			case "DW_FEEL_STATE":
				return buzz().state();
			case "DW_REMINDERS_STATUS":
				return Reminders.status(context());
			case "DW_TABLE_STATE":
				return camera().state();
			case "DW_TABLE_FRAME":
				return camera().newest();
			default:
				return "";
		}
	}

	@Override
	public void onMainResume() {
		camera().back();
	}

	@Override
	public void onMainPause() {
		camera().away();
	}

	@Override
	public void onMainRequestPermissionsResult(int asked, String[] permissions, int[] answers) {
		if (asked == Sight.ASKED) {
			camera().answered(answers != null && answers.length > 0 && answers[0] == PackageManager.PERMISSION_GRANTED);
		} else if (asked == Reminders.ASKED) {
			Reminders.set(context());
		}
	}
}
