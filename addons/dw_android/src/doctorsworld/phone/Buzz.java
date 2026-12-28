package doctorsworld.phone;

import android.content.Context;
import android.media.AudioAttributes;
import android.os.Build;
import android.os.Handler;
import android.os.HandlerThread;
import android.os.SystemClock;
import android.os.VibrationEffect;
import android.os.Vibrator;
import android.util.Log;

/**
 * What the hand holding the phone feels, on Android. The game (Feel in
 * game/core/feel.gd) decides what everything feels like, and says it in the
 * same words as to an iPhone (addons/dw_feel/feel_ios.cpp):
 *
 * <pre>
 * DW1 NUMBER ORDER;NUMBER ORDER;...     numbers only go up
 *   play AT,FOR,HARD,CRISP ...          milliseconds, and 0 to 100
 *   hold HARD CRISP                     something under the finger
 *   rest                                nothing held any more
 *   sleep                               the player turned it off
 * </pre>
 *
 * A motor can't be crisp or dull, so a dull knock is a longer one. Phones
 * that have small ready-made clicks give those for the crisp ones.
 */
final class Buzz {
	private static final int MOST = 32;
	/** A knock lasts this long (milliseconds): a crisp one, and what a dull one has more. */
	private static final int KNOCK = 12;
	private static final int DULLER = 22;
	private static final int KEEP_HOLDING = 300;
	/** The same pressure is said again only after this long. */
	private static final int HELD_ENOUGH = 180;

	private final Vibrator motor;
	private final boolean shades;
	private final boolean clicks;
	private final Handler hand;
	private final AudioAttributes game = new AudioAttributes.Builder().setUsage(AudioAttributes.USAGE_GAME)
			.setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION).build();
	private volatile int played;
	private volatile int failed;
	private long last;
	private long heldAt;
	private int heldHard = -100;

	Buzz(Context context) {
		motor = (Vibrator) context.getSystemService(Context.VIBRATOR_SERVICE);
		boolean moves = motor != null && motor.hasVibrator();
		shades = moves && Build.VERSION.SDK_INT >= 26 && motor.hasAmplitudeControl();
		clicks = moves && Build.VERSION.SDK_INT >= 30
				&& motor.areAllPrimitivesSupported(VibrationEffect.Composition.PRIMITIVE_CLICK, VibrationEffect.Composition.PRIMITIVE_TICK);
		if (moves) {
			HandlerThread thread = new HandlerThread("dw_buzz");
			thread.start();
			hand = new Handler(thread.getLooper());
		} else {
			hand = null;
		}
	}

	/** "none" when there is nothing to move, or how many were played and how many went wrong. */
	String state() {
		return hand == null ? "none" : (clicks ? "clicks " : shades ? "motor " : "simple ") + played + " " + failed;
	}

	void obey(final String orders) {
		if (hand != null && orders.startsWith("DW1 ")) {
			hand.post(() -> {
				for (String one : orders.substring(4).split(";")) {
					int gap = one.indexOf(' ');
					try {
						long number = Long.parseLong(one.substring(0, Math.max(gap, 0)));
						if (number > last) {
							last = number;
							carryOut(one.substring(gap + 1));
						}
					} catch (RuntimeException error) {
						failed++;
						Log.w("DoctorsWorld", "buzz: " + one, error);
					}
				}
			});
		}
	}

	private void carryOut(String order) {
		String[] words = order.split(" ");
		switch (words[0]) {
			case "play":
				int[][] beats = new int[Math.min(words.length - 1, MOST)][];
				for (int index = 0; index < beats.length; index++) {
					String[] parts = words[index + 1].split(",");
					beats[index] = new int[] { Integer.parseInt(parts[0]), Integer.parseInt(parts[1]), Integer.parseInt(parts[2]),
						Integer.parseInt(parts[3]) };
				}
				play(beats);
				break;
			case "hold":
				hold(Integer.parseInt(words[1]));
				break;
			default:
				motor.cancel();
				heldHard = -100;
		}
	}

	private void play(int[][] beats) {
		if (beats.length == 0) {
			return;
		}
		heldHard = -100;
		VibrationEffect effect = null;
		if (clicks) {
			effect = asClicks(beats);
		}
		long[][] steps = asSteps(beats);
		if (effect == null && Build.VERSION.SDK_INT >= 26) {
			int[] hard = new int[steps[1].length];
			for (int index = 0; index < hard.length; index++) {
				hard[index] = (int) steps[1][index];
			}
			effect = VibrationEffect.createWaveform(steps[0], hard, -1);
		}
		if (effect != null) {
			motor.vibrate(effect, game);
		} else {
			// Before Android 8 it is on or off: off first, then on, in turn.
			motor.vibrate(onAndOff(steps), -1);
		}
		played++;
	}

	private void hold(int hard) {
		long now = SystemClock.uptimeMillis();
		if (Math.abs(hard - heldHard) < 8 && now - heldAt < HELD_ENOUGH) {
			return;
		}
		heldAt = now;
		heldHard = hard;
		if (Build.VERSION.SDK_INT >= 26) {
			motor.vibrate(VibrationEffect.createOneShot(KEEP_HOLDING, strength(hard)), game);
		} else if (hard > 30) {
			motor.vibrate(KEEP_HOLDING);
		}
		played++;
	}

	/** 0 to 100 as the motor's 1 to 255. Under a quarter most motors don't turn at all. */
	static int strength(int hard) {
		return Math.max(1, Math.min(255, Math.round(48 + 207 * Math.min(hard, 100) / 100.0f)));
	}

	static int lasts(int[] beat) {
		return beat[1] > 0 ? beat[1] : KNOCK + DULLER * (100 - beat[3]) / 100;
	}

	/** The beats as steps of the motor, one after another: how long each is, and how strong (0 for a pause). */
	static long[][] asSteps(int[][] beats) {
		long[] times = new long[beats.length * 2];
		long[] hard = new long[beats.length * 2];
		int count = 0;
		int now = 0;
		for (int index = 0; index < beats.length; index++) {
			int at = Math.max(beats[index][0], now);
			int until = at + lasts(beats[index]);
			if (index + 1 < beats.length && beats[index + 1][0] > at) {
				until = Math.min(until, beats[index + 1][0]);
			}
			if (at > now) {
				times[count] = at - now;
				hard[count++] = 0;
			}
			times[count] = until - at;
			hard[count++] = strength(beats[index][2]);
			now = until;
		}
		return new long[][] { java.util.Arrays.copyOf(times, count), java.util.Arrays.copyOf(hard, count) };
	}

	private static long[] onAndOff(long[][] steps) {
		long[] out = new long[steps[0].length + 1];
		int count = steps[1][0] == 0 ? 0 : 1;
		for (int index = 0; index < steps[0].length; index++) {
			boolean on = steps[1][index] > 0;
			if (on == (count % 2 == 0)) { // Two of a kind in a row are one.
				out[count - 1] += steps[0][index];
			} else {
				out[count++] = steps[0][index];
			}
		}
		return java.util.Arrays.copyOf(out, count);
	}

	/** Only for beats that are all crisp knocks; null for others. */
	private VibrationEffect asClicks(int[][] beats) {
		if (Build.VERSION.SDK_INT < 30) {
			return null;
		}
		VibrationEffect.Composition all = VibrationEffect.startComposition();
		int now = 0;
		for (int[] beat : beats) {
			if (beat[1] > 0 || beat[3] < 50) {
				return null;
			}
			int gap = Math.max(0, beat[0] - now);
			all.addPrimitive(beat[2] >= 50 ? VibrationEffect.Composition.PRIMITIVE_CLICK : VibrationEffect.Composition.PRIMITIVE_TICK,
					Math.min(1.0f, beat[2] / 100.0f), gap);
			now = beat[0] + KNOCK;
		}
		return all.compose();
	}
}
