package doctorsworld.phone;

import java.nio.ByteBuffer;
import java.nio.ByteOrder;
import java.nio.file.Files;
import java.nio.file.Paths;

/**
 * The Android sums find the same mug on the same desk as the iPhone's
 * (things_say.cpp writes down what those say), and still find it in the much
 * smaller picture an Android phone's depth finder gives.
 */
public final class ThingsTest {
	private static int wrong = 0;

	private static void expect(boolean good, String what) {
		System.out.println((good ? "ok    " : "WRONG ") + what);
		wrong += good ? 0 : 1;
	}

	public static void main(String[] words) throws Exception {
		ByteBuffer from = ByteBuffer.wrap(Files.readAllBytes(Paths.get(words[0]))).order(ByteOrder.LITTLE_ENDIAN);
		int turns = from.getInt();
		Things things = new Things();
		Things few = new Things();
		for (int turn = 0; turn < turns; turn++) {
			Things.Ask ask = new Things.Ask();
			ask.width = from.getInt();
			ask.height = from.getInt();
			int loose = from.getInt();
			boolean flat = from.getInt() != 0;
			if (from.getInt() != 0) {
				things = new Things();
				few = new Things();
			}
			ask.near = floats(from, ask.width * ask.height);
			ask.view = floats(from, 16);
			ask.lens = floats(from, 4);
			ask.point = floats(from, loose * 3);
			float[] desk = floats(from, 12);
			if (flat) {
				ask.corner = desk;
				ask.corners = new int[] { 4 };
				ask.upright = new boolean[] { false };
			}
			int said = from.getInt();
			byte[] marks = new byte[ask.width * ask.height * 2];
			from.get(marks);
			byte[] ours = new byte[marks.length];
			int found = things.find(ask, ours);
			int off = 0;
			for (int index = 0; found >= 0 && index < marks.length; index++) {
				off += Math.abs((marks[index] & 255) - (ours[index] & 255)) > 1 ? 1 : 0;
			}
			expect(Math.abs(found - said) <= 20 && off <= 80, "scene " + turn + ": the iPhone says " + said + ", we say " + found + ", " + off
					+ " points differ");
			Things.Ask small = shrink(ask, 320, 242);
			byte[] less = new byte[small.width * small.height * 2];
			int then = few.find(small, less);
			double share = (double) small.width * small.height / (ask.width * ask.height);
			expect(said < 0 ? then < 0 : Math.abs(then - said * share) <= Math.max(120.0, said * share * 0.15),
					"scene " + turn + ": in a small picture " + then + ", expected about " + Math.round(said * share));
		}
		System.out.println(wrong == 0 ? "ALL GOOD" : wrong + " WRONG");
		System.exit(wrong == 0 ? 0 : 1);
	}

	private static float[] floats(ByteBuffer from, int count) {
		float[] out = new float[count];
		for (int index = 0; index < count; index++) {
			out[index] = from.getFloat();
		}
		return out;
	}

	private static Things.Ask shrink(Things.Ask ask, int width, int height) {
		Things.Ask out = new Things.Ask();
		out.width = width;
		out.height = height;
		out.view = ask.view;
		out.point = ask.point;
		out.corner = ask.corner;
		out.corners = ask.corners;
		out.upright = ask.upright;
		out.spot = ask.spot;
		out.near = new float[width * height];
		for (int y = 0; y < height; y++) {
			for (int x = 0; x < width; x++) {
				out.near[y * width + x] = ask.near[(y * ask.height / height) * ask.width + x * ask.width / width];
			}
		}
		out.lens = new float[] { ask.lens[0] * width / ask.width, ask.lens[1] * height / ask.height, ask.lens[2] * width / ask.width,
			ask.lens[3] * height / ask.height };
		return out;
	}
}
