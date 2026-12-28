package doctorsworld.phone;

/** The sums in Page and Buzz that need no phone: from the picture to the screen, the depth picture in between, and beats as steps. */
public final class PageTest {
	private static int wrong = 0;

	private static void expect(boolean good, String what) {
		System.out.println((good ? "ok    " : "WRONG ") + what);
		wrong += good ? 0 : 1;
	}

	private static boolean near(float one, float other) {
		return Math.abs(one - other) < 1e-4f;
	}

	public static void main(String[] words) {
		// A long screen shows the middle strip of a 4 by 3 picture: its top edge is a fifth down.
		float[] crop = new float[6];
		Page.turnRound(1.0f, 0.0f, 0.0f, 0.6f, 0.0f, 0.2f, crop);
		expect(near(crop[0] * 0.5f + crop[2] * 0.2f + crop[4], 0.5f) && near(crop[1] * 0.5f + crop[3] * 0.2f + crop[5], 0.0f), "the strip's top is the screen's top");
		expect(near(crop[1] + crop[3] * 0.8f + crop[5], 1.0f), "and its bottom the screen's bottom");
		// The phone the other way round.
		Page.turnRound(-1.0f, 0.0f, 0.0f, -0.6f, 1.0f, 0.8f, crop);
		expect(near(crop[0] + crop[2] * 0.8f + crop[4], 0.0f) && near(crop[1] + crop[3] * 0.8f + crop[5], 0.0f), "turned round, the other corner is the first");
		// On its side.
		Page.turnRound(0.0f, 1.0f, -1.0f, 0.0f, 1.0f, 0.0f, crop);
		expect(near(crop[0] * 0.75f + crop[2] * 0.25f + crop[4], 0.25f) && near(crop[1] * 0.75f + crop[3] * 0.25f + crop[5], 0.25f), "and on its side");

		// A mug (two to the metre) in front of a wall (one to the metre).
		float[] rough = new float[8 * 6];
		for (int index = 0; index < rough.length; index++) {
			rough[index] = index % 8 >= 4 ? 2.0f : 1.0f;
		}
		float[] fine = Page.between(rough, 8, 6, 16, 12);
		boolean clean = true;
		for (int index = 0; index < fine.length; index++) {
			clean &= near(fine[index], index % 16 >= 8 ? 2.0f : 1.0f);
		}
		expect(clean, "the mug keeps its edge");
		rough = new float[] { 1.0f, 1.04f, 1.0f, 1.04f };
		fine = Page.between(rough, 2, 2, 4, 4);
		expect(fine[1] > 1.0f && fine[1] < fine[2] && fine[2] < 1.04f, "and a slope has no steps");

		// Two rings, and a knock that is dull.
		long[][] steps = Buzz.asSteps(new int[][] { { 0, 350, 70, 50 }, { 600, 0, 100, 0 } });
		expect(steps[0].length == 3 && steps[0][0] == 350 && steps[0][1] == 250 && steps[0][2] == 34, "a ring, a pause, a dull knock");
		expect(steps[1][1] == 0 && steps[1][2] == 255 && steps[1][0] < 255 && steps[1][0] > 150, "as hard as they should be");
		if (wrong > 0) {
			System.exit(1);
		}
	}
}
