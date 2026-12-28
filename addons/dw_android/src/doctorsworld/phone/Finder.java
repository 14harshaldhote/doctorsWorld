package doctorsworld.phone;

import android.content.Context;
import android.content.res.AssetManager;
import android.os.Handler;
import android.os.HandlerThread;
import android.util.Log;
import java.io.InputStream;
import java.nio.ByteBuffer;
import java.nio.ByteOrder;
import java.util.HashMap;
import java.util.Map;
import org.tensorflow.lite.Interpreter;

/**
 * Says whether a person, a cat or a dog is in the picture, and where: so
 * that nothing sharp is pointed at anybody and the player is stopped before
 * walking into them. A small ready-made network (EfficientDet-Lite0) does it
 * on the phone, on a thread of its own. It learns that somebody is there,
 * not who, and the picture goes nowhere.
 */
final class Finder {
	static final int SIDE = 320;
	static final String NETWORK = "addons/dw_android/people.tflite";
	private static final int MOST = 25;
	/** The network is modest: from 0.3 on it is mostly right. The game wants 0.45 (RoomPeople.SURE). */
	private static final float RIGHT_FROM = 0.3f;
	private static final float SURE = 0.45f;

	/** One of them: 1 a person, 2 a cat, 3 a dog, how sure, and where in the picture as shares of it. */
	static final class Found {
		int kind;
		float sure;
		float left;
		float top;
		float right;
		float bottom;
	}

	interface Answer {
		void found(Found[] somebody, double seconds);
	}

	private final Context context;
	private final Handler hand;
	private Interpreter network;
	private boolean broken;

	Finder(Context context) {
		this.context = context;
		HandlerThread thread = new HandlerThread("dw_finder", android.os.Process.THREAD_PRIORITY_BACKGROUND);
		thread.start();
		hand = new Handler(thread.getLooper());
	}

	/** picture: SIDE by SIDE points of red, green and blue. The answer comes on the finder's thread. */
	void look(final ByteBuffer picture, final Answer answer) {
		hand.post(() -> {
			long from = System.nanoTime();
			Found[] found = new Found[0];
			try {
				if (network == null && !broken) {
					network = load(context.getAssets());
				}
				if (network != null) {
					found = ask(network, picture);
				}
			} catch (RuntimeException | java.io.IOException | LinkageError error) {
				broken = true;
				Log.w("DoctorsWorld", "nobody can be looked for", error);
			}
			answer.found(found, (System.nanoTime() - from) / 1e9);
		});
	}

	void rest() {
		hand.post(() -> {
			if (network != null) {
				network.close();
				network = null;
			}
		});
	}

	static Interpreter load(AssetManager assets) throws java.io.IOException {
		try (InputStream in = assets.open(NETWORK)) {
			ByteBuffer all = ByteBuffer.allocateDirect(8 << 20).order(ByteOrder.nativeOrder());
			byte[] some = new byte[1 << 16];
			for (int read = in.read(some); read > 0; read = in.read(some)) {
				all.put(some, 0, read);
			}
			all.flip();
			return new Interpreter(all, new Interpreter.Options().setNumThreads(2));
		}
	}

	static Found[] ask(Interpreter network, ByteBuffer picture) {
		float[][][] places = new float[1][MOST][4];
		float[][] kinds = new float[1][MOST];
		float[][] sure = new float[1][MOST];
		float[] count = new float[1];
		Map<Integer, Object> out = new HashMap<>();
		out.put(0, places);
		out.put(1, kinds);
		out.put(2, sure);
		out.put(3, count);
		picture.rewind();
		network.runForMultipleInputsOutputs(new Object[] { picture }, out);
		Found[] found = new Found[MOST];
		int some = 0;
		for (int index = 0; index < Math.min(MOST, (int) count[0]); index++) {
			// The network's list of things starts at the person; the cat and the dog are 17th and 18th.
			int kind = kinds[0][index] == 0.0f ? 1 : kinds[0][index] == 16.0f ? 2 : kinds[0][index] == 17.0f ? 3 : 0;
			if (kind == 0 || sure[0][index] < RIGHT_FROM * 0.5f) {
				continue;
			}
			Found one = new Found();
			one.kind = kind;
			one.sure = Math.min(1.0f, sure[0][index] >= RIGHT_FROM
					? SURE + (sure[0][index] - RIGHT_FROM) * (1.0f - SURE) / (1.0f - RIGHT_FROM) : sure[0][index] * SURE / RIGHT_FROM);
			one.top = places[0][index][0];
			one.left = places[0][index][1];
			one.bottom = places[0][index][2];
			one.right = places[0][index][3];
			found[some++] = one;
		}
		return java.util.Arrays.copyOf(found, some);
	}
}
