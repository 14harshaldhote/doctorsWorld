package doctorsworld.phone;

import java.util.Arrays;

/**
 * What stands in front of the ward: the sums. The same ones as in
 * addons/dw_table/things.cpp, where every step is explained; a change there
 * belongs here too (tests/android/ThingsTest.java compares the two).
 *
 * On an iPhone a small network says what is nearer than what. An Android
 * phone's own depth finder already gives distances, but they are off by a
 * little here and there, so they are read against the measured table and the
 * loose points in the same way.
 *
 * The picture may be smaller than the network's 518 points across: whatever
 * is counted in points shrinks with it.
 */
final class Things {
	static final float NEAREST = 0.15f;
	static final float FURTHEST = 12.0f;
	private static final float SURE = 0.90f;
	private static final float STILL = 0.955f;
	private static final float STILL_THERE = 0.975f;
	private static final float LOW = 0.04f;

	/** One picture and all that is known about the room it was taken in. */
	static final class Ask {
		float[] near;
		int width;
		int height;
		float[] view = new float[16];
		float[] lens = new float[4];
		float[] point = new float[0]; // x, y, z one after another
		float[] corner = new float[0];
		int[] corners = new int[0];
		boolean[] upright = new boolean[0];
		float[] spot = new float[3];
	}

	private static final class Flat {
		final float[] at = new float[3];
		final float[] normal = new float[3];
		int from;
		int corners;
		boolean wall;
	}

	// How the numbers were read last time, and what was a thing.
	private float by;
	private float rest;
	private float agree;
	private byte[] thing = new byte[0];
	private final float[] thenView = new float[16];
	private final float[] thenLens = new float[4];

	// This picture.
	private Ask ask;
	private final float[] from = new float[3];
	private final float[][] way = new float[3][3];

	// The known places: the network's number, 1 / metres, how much it counts.
	private float[] number = new float[2048];
	private float[] close = new float[2048];
	private float[] weight = new float[2048];
	private int known;

	private void know(float one, float two, float three) {
		if (known == number.length) {
			number = Arrays.copyOf(number, known * 2);
			close = Arrays.copyOf(close, known * 2);
			weight = Arrays.copyOf(weight, known * 2);
		}
		number[known] = one;
		close[known] = two;
		weight[known++] = three;
	}

	static byte farCode(float metres) {
		if (!(metres > NEAREST)) {
			return 1;
		}
		double code = 1.0 + 254.0 * Math.log(metres / NEAREST) / Math.log(FURTHEST / NEAREST);
		return (byte) (int) Math.rint(Math.min(code, 255.0));
	}

	private void aim() {
		float[] v = ask.view;
		for (int row = 0; row < 3; row++) {
			for (int column = 0; column < 3; column++) {
				way[row][column] = v[column * 4 + row];
			}
		}
		for (int axis = 0; axis < 3; axis++) {
			from[axis] = -(way[0][axis] * v[12] + way[1][axis] * v[13] + way[2][axis] * v[14]);
		}
	}

	private void through(float x, float y, float[] out) {
		float right = (x - ask.lens[2]) / ask.lens[0];
		float up = (ask.lens[3] - y) / ask.lens[1];
		for (int axis = 0; axis < 3; axis++) {
			out[axis] = way[0][axis] * right + way[1][axis] * up - way[2][axis];
		}
	}

	private static float dotted(float[] a, float[] b) {
		return a[0] * b[0] + a[1] * b[1] + a[2] * b[2];
	}

	private Flat lie(int first, int corners, boolean wall) {
		Flat flat = new Flat();
		flat.from = first;
		flat.corners = corners;
		flat.wall = wall;
		float[] c = ask.corner;
		float[] normal = flat.normal;
		for (int index = 0; index < corners; index++) {
			int one = (first + index) * 3;
			int next = (first + (index + 1) % corners) * 3;
			normal[0] += (c[one + 1] - c[next + 1]) * (c[one + 2] + c[next + 2]);
			normal[1] += (c[one + 2] - c[next + 2]) * (c[one] + c[next]);
			normal[2] += (c[one] - c[next]) * (c[one + 1] + c[next + 1]);
			for (int axis = 0; axis < 3; axis++) {
				flat.at[axis] += c[one + axis] / corners;
			}
		}
		float size = (float) Math.sqrt(dotted(normal, normal));
		if (!(size > 1e-4f)) {
			return null;
		}
		for (int axis = 0; axis < 3; axis++) {
			normal[axis] /= size;
		}
		return flat;
	}

	private float meets(float[] along, Flat flat, boolean within) {
		float towards = dotted(along, flat.normal);
		if (Math.abs(towards) < 0.02f) {
			return 0.0f;
		}
		float deep = ((flat.at[0] - from[0]) * flat.normal[0] + (flat.at[1] - from[1]) * flat.normal[1]
				+ (flat.at[2] - from[2]) * flat.normal[2]) / towards;
		if (deep < 0.05f || deep > 20.0f) {
			return 0.0f;
		}
		if (!within) {
			return deep;
		}
		int skip = Math.abs(flat.normal[0]) > Math.abs(flat.normal[1]) ? 0 : 1;
		skip = Math.abs(flat.normal[2]) > Math.abs(flat.normal[skip]) ? 2 : skip;
		int a = (skip + 1) % 3;
		int b = (skip + 2) % 3;
		float x = from[a] + along[a] * deep;
		float y = from[b] + along[b] * deep;
		float[] c = ask.corner;
		boolean inside = false;
		for (int index = 0, before = flat.corners - 1; index < flat.corners; before = index++) {
			int one = (flat.from + index) * 3;
			int other = (flat.from + before) * 3;
			if ((c[one + b] > y) != (c[other + b] > y)
					&& x < (c[other + a] - c[one + a]) * (y - c[one + b]) / (c[other + b] - c[one + b]) + c[one + a]) {
				inside = !inside;
			}
		}
		return inside ? deep : 0.0f;
	}

	private float agreeing(int count, float slope, float and, float within) {
		float sum = 0.0f;
		for (int index = 0; index < count; index++) {
			float said = slope * number[index] + and;
			if (Math.abs(said - close[index]) < within * close[index]) {
				sum += weight[index];
			}
		}
		return sum;
	}

	/** Reads the first so many of the known places. True when it worked: by, rest and agree say how. */
	private boolean readNumbers(int count) {
		float all = 0.0f;
		for (int index = 0; index < count; index++) {
			all += weight[index];
		}
		if (count < 16 || all < 12.0f) {
			return false;
		}
		float best = 0.0f;
		float slope = 0.0f;
		float and = 0.0f;
		if (by > 0.0f) {
			best = agreeing(count, by, rest, 0.05f) * 1.02f;
			slope = by;
			and = rest;
		}
		int dice = (int) 2463534242L;
		for (int turn = 0; turn < 240; turn++) {
			dice ^= dice << 13;
			dice ^= dice >>> 17;
			dice ^= dice << 5;
			int one = Integer.remainderUnsigned(dice, count);
			int other = Integer.remainderUnsigned(dice >>> 12, count);
			if (Math.abs(number[one] - number[other]) < 1e-3f) {
				continue;
			}
			float steep = (close[one] - close[other]) / (number[one] - number[other]);
			float left = close[one] - steep * number[one];
			if (!(steep > 1e-4f)) {
				continue;
			}
			float sum = agreeing(count, steep, left, 0.05f);
			if (sum > best) {
				best = sum;
				slope = steep;
				and = left;
			}
		}
		if (!(slope > 0.0f)) {
			return false;
		}
		for (int turn = 0; turn < 3; turn++) {
			double n = 0.0;
			double x = 0.0;
			double y = 0.0;
			double xx = 0.0;
			double xy = 0.0;
			for (int index = 0; index < count; index++) {
				if (Math.abs(slope * number[index] + and - close[index]) > 0.07f * close[index]) {
					continue;
				}
				double heavy = weight[index] / (close[index] * close[index]);
				n += heavy;
				x += heavy * number[index];
				y += heavy * close[index];
				xx += heavy * number[index] * number[index];
				xy += heavy * number[index] * close[index];
			}
			double under = n * xx - x * x;
			if (!(under > 1e-9 * n * xx)) {
				break;
			}
			double steep = (n * xy - x * y) / under;
			if (!(steep > 1e-4)) {
				break;
			}
			slope = (float) steep;
			and = (float) ((y - steep * x) / n);
		}
		by = slope;
		rest = and;
		agree = agreeing(count, slope, and, 0.07f) / all;
		return agree > 0.4f;
	}

	private static boolean solve(double[][] m, double[] out) {
		for (int step = 0; step < 3; step++) {
			int most = step;
			for (int row = step + 1; row < 3; row++) {
				most = Math.abs(m[row][step]) > Math.abs(m[most][step]) ? row : most;
			}
			if (Math.abs(m[most][step]) < 1e-9) {
				return false;
			}
			double[] kept = m[step];
			m[step] = m[most];
			m[most] = kept;
			for (int row = 0; row < 3; row++) {
				if (row != step) {
					double times = m[row][step] / m[step][step];
					for (int column = step; column < 4; column++) {
						m[row][column] -= times * m[step][column];
					}
				}
			}
		}
		for (int row = 0; row < 3; row++) {
			out[row] = m[row][3] / m[row][row];
		}
		return true;
	}

	private static void smooth(float[] values, int width, int height, int reach) {
		float[] line = new float[Math.max(width, height)];
		for (int pass = 0; pass < 2; pass++) {
			int lines = pass == 0 ? height : width;
			int length = pass == 0 ? width : height;
			int step = pass == 0 ? 1 : width;
			for (int one = 0; one < lines; one++) {
				int first = pass == 0 ? one * width : one;
				for (int at = 0; at < length; at++) {
					line[at] = values[first + at * step];
				}
				for (int at = 0; at < length; at++) {
					int start = Math.max(at - reach, 0);
					int end = Math.min(at + reach, length - 1);
					float sum = 0.0f;
					for (int other = start; other <= end; other++) {
						sum += line[other];
					}
					values[first + at * step] = sum / (end - start + 1);
				}
			}
		}
	}

	private boolean wasThere(int x, int y, float metres, float[] along) {
		int width = ask.width;
		if (thing.length != width * ask.height) {
			return false;
		}
		through(x + 0.5f, y + 0.5f, along);
		float ax = from[0] + along[0] * metres;
		float ay = from[1] + along[1] * metres;
		float az = from[2] + along[2] * metres;
		float[] v = thenView;
		float deep = -(v[2] * ax + v[6] * ay + v[10] * az + v[14]);
		if (deep < 0.05f) {
			return false;
		}
		int thenX = (int) (thenLens[2] + thenLens[0] * (v[0] * ax + v[4] * ay + v[8] * az + v[12]) / deep);
		int thenY = (int) (thenLens[3] - thenLens[1] * (v[1] * ax + v[5] * ay + v[9] * az + v[13]) / deep);
		return thenX >= 0 && thenY >= 0 && thenX < width && thenY < ask.height && thing[thenY * width + thenX] != 0;
	}

	/**
	 * Marks the things in the picture: two bytes a point, 255 for a thing and
	 * 0 for none, and how far away it is. Returns how many points are part of
	 * one, or -1 when nothing can be said about this picture.
	 */
	int find(Ask asked, byte[] out) {
		ask = asked;
		final int width = ask.width;
		final int height = ask.height;
		final int all = width * height;
		final float small = width / 518.0f;
		final int slope = Math.max(2, Math.round(8 * small));
		final int past = Math.max(2, Math.round(6 * small));
		final int even = Math.max(1, Math.round(3 * small));
		final int apart = Math.max(4, Math.round(14 * small));
		final int crumbs = Math.max(12, Math.round(60 * small * small));
		Arrays.fill(out, 0, all * 2, (byte) 0);
		aim();
		Flat[] flats = new Flat[ask.corners.length];
		int count = 0;
		int first = 0;
		for (int index = 0; index < ask.corners.length; index++) {
			Flat flat = ask.corners[index] >= 3 ? lie(first, ask.corners[index], ask.upright[index]) : null;
			if (flat != null) {
				flats[count++] = flat;
			}
			first += ask.corners[index];
		}
		flats = Arrays.copyOf(flats, count);
		final float ground = ask.spot[1];
		float[] along = new float[3];

		known = 0;
		for (int index = 0; index + 2 < ask.point.length; index += 3) {
			along[0] = ask.point[index] - from[0];
			along[1] = ask.point[index + 1] - from[1];
			along[2] = ask.point[index + 2] - from[2];
			float deep = -dotted(along, way[2]);
			if (!(deep > 0.08f && deep < 8.0f)) {
				continue;
			}
			int x = (int) (ask.lens[2] + ask.lens[0] * dotted(along, way[0]) / deep);
			int y = (int) (ask.lens[3] - ask.lens[1] * dotted(along, way[1]) / deep);
			if (x >= 1 && y >= 1 && x < width - 1 && y < height - 1) {
				know(ask.near[y * width + x], 1.0f / deep, 1.0f);
			}
		}
		final int loose = known;
		for (int y = apart / 2; y < height; y += apart) {
			for (int x = apart / 2; x < width; x += apart) {
				through(x + 0.5f, y + 0.5f, along);
				float nearest = 0.0f;
				for (Flat flat : flats) {
					float deep = meets(along, flat, true);
					nearest = deep > 0.0f && (nearest == 0.0f || deep < nearest) ? deep : nearest;
				}
				if (nearest > 0.0f) {
					know(ask.near[y * width + x], 1.0f / nearest, 1.0f);
				}
			}
		}
		if (known > loose) {
			float share = Math.min(1.0f, Math.max(loose, 40.0f) / (known - loose));
			Arrays.fill(weight, loose, known, share);
		}
		final float beforeBy = by;
		final float beforeRest = rest;
		final float beforeAgree = agree;
		boolean good = readNumbers(known);
		if (!good || agree < 0.6f) {
			float gotBy = by;
			float gotRest = rest;
			float gotAgree = agree;
			by = beforeBy;
			rest = beforeRest;
			agree = beforeAgree;
			if (readNumbers(loose) && agree > (good ? gotAgree : 0.0f) + 0.1f) {
				good = true;
			} else {
				by = gotBy;
				rest = gotRest;
				agree = gotAgree;
			}
		}
		if (!good) {
			by = beforeBy;
			rest = beforeRest;
			agree = beforeAgree;
			return -1;
		}

		float[] metres = new float[all];
		float[] behind = new float[all];
		double[][] sums = new double[3][4];
		double[] row = new double[3];
		double flatPoints = 0.0;
		for (int y = 0; y < height; y++) {
			for (int x = 0; x < width; x++) {
				int at = y * width + x;
				through(x + 0.5f, y + 0.5f, along);
				float deep = along[1] < -0.02f ? (ground - from[1]) / along[1] : 0.0f;
				behind[at] = deep > 0.05f && deep < 20.0f ? deep : 20.0f;
				float nearer = by * ask.near[at] + rest;
				metres[at] = nearer > 1.0f / FURTHEST ? 1.0f / nearer : FURTHEST;
				float ratio = metres[at] / behind[at];
				if ((x & 3) == 0 && (y & 3) == 0 && ratio > 0.94f && ratio < 1.07f) {
					row[0] = 1.0;
					row[1] = (double) x / width - 0.5;
					row[2] = (double) y / height - 0.5;
					for (int one = 0; one < 3; one++) {
						for (int other = 0; other < 3; other++) {
							sums[one][other] += row[one] * row[other];
						}
						sums[one][3] += row[one] * ratio;
					}
					flatPoints += 1.0;
				}
			}
		}
		double[] bent = { 1.0, 0.0, 0.0 };
		if (flatPoints > 200.0 * small * small && !solve(sums, bent)) {
			bent[0] = 1.0;
			bent[1] = 0.0;
			bent[2] = 0.0;
		}
		float[] high = new float[all];
		for (int y = 0; y < height; y++) {
			for (int x = 0; x < width; x++) {
				int at = y * width + x;
				double level = bent[0] + bent[1] * ((double) x / width - 0.5) + bent[2] * ((double) y / height - 0.5);
				level = level < 0.92 ? 0.92 : level > 1.08 ? 1.08 : level;
				metres[at] = (float) (metres[at] / level);
				through(x + 0.5f, y + 0.5f, along);
				high[at] = from[1] + along[1] * metres[at] - ground;
			}
		}
		smooth(high, width, height, even);

		byte[] mark = new byte[all];
		for (int y = 0; y < height; y++) {
			for (int x = 0; x < width; x++) {
				int at = y * width + x;
				float ratio = metres[at] / behind[at];
				if (ratio >= STILL_THERE || (ratio >= STILL && !wasThere(x, y, metres[at], along))) {
					continue;
				}
				if (high[at] < LOW) {
					float steep = 0.25f * slope * metres[at] / ask.lens[1];
					boolean above = y >= slope && Math.abs(high[at - slope * width] - high[at]) < steep;
					boolean below = y + slope < height && Math.abs(high[at] - high[at + slope * width]) < steep;
					if (above || below) {
						continue;
					}
				}
				boolean wall = false;
				for (Flat flat : flats) {
					if (flat.wall && !wall) {
						through(x + 0.5f, y + 0.5f, along);
						float deep = meets(along, flat, false);
						wall = deep > 0.0f && metres[at] > deep * 0.92f;
					}
				}
				if (!wall) {
					mark[at] = (byte) (ratio < SURE ? 2 : 1);
				}
			}
		}

		int[] queue = new int[all];
		boolean[] seen = new boolean[all];
		int points = 0;
		int[] beside = new int[4];
		for (int start = 0; start < all; start++) {
			if (mark[start] != 2 || seen[start]) {
				continue;
			}
			int size = 0;
			queue[size++] = start;
			seen[start] = true;
			int sure = 0;
			int alongTop = 0;
			for (int next = 0; next < size; next++) {
				int at = queue[next];
				int x = at % width;
				int y = at / width;
				sure += mark[at] == 2 ? 1 : 0;
				alongTop += y == 0 ? 1 : 0;
				beside[0] = x > 0 ? at - 1 : -1;
				beside[1] = x + 1 < width ? at + 1 : -1;
				beside[2] = y > 0 ? at - width : -1;
				beside[3] = y + 1 < height ? at + width : -1;
				for (int other : beside) {
					if (other < 0 || seen[other] || mark[other] == 0
							|| Math.abs(metres[other] - metres[at]) > 0.08f * metres[at]) {
						continue;
					}
					seen[other] = true;
					queue[size++] = other;
				}
			}
			boolean huge = size > all * 0.45 || alongTop > width * 0.8f;
			if (sure < crumbs) {
				continue;
			}
			for (int index = 0; index < size; index++) {
				int at = queue[index];
				if (huge && !wasThere(at % width, at / width, metres[at], along)) {
					continue;
				}
				out[at * 2] = (byte) 255;
				out[at * 2 + 1] = farCode(metres[at]);
				points++;
			}
		}
		if (thing.length != all) {
			thing = new byte[all];
		}
		for (int at = 0; at < all; at++) {
			thing[at] = out[at * 2];
		}
		System.arraycopy(ask.view, 0, thenView, 0, 16);
		System.arraycopy(ask.lens, 0, thenLens, 0, 4);
		if (points > 0) {
			spread(out, width, height, past);
			soften(out, width, height);
		}
		return points;
	}

	/** The nearest distance goes on past the edges, to the sides and then up and down. */
	private static void spread(byte[] out, int width, int height, int past) {
		int[] line = new int[Math.max(width, height)];
		for (int pass = 0; pass < 2; pass++) {
			int lines = pass == 0 ? height : width;
			int length = pass == 0 ? width : height;
			int step = (pass == 0 ? 1 : width) * 2;
			for (int one = 0; one < lines; one++) {
				int first = (pass == 0 ? one * width : one) * 2 + 1;
				for (int at = 0; at < length; at++) {
					line[at] = out[first + at * step] & 255;
				}
				for (int at = 0; at < length; at++) {
					if (line[at] != 0 && out[first + at * step - 1] != 0) {
						continue;
					}
					int nearest = 256;
					int until = Math.min(at + past, length - 1);
					for (int other = Math.max(at - past, 0); other <= until; other++) {
						nearest = line[other] != 0 && line[other] < nearest ? line[other] : nearest;
					}
					out[first + at * step] = (byte) (nearest < 256 ? nearest : 0);
				}
			}
		}
	}

	/** A soft edge, or one would see the points of so small a picture. */
	private static void soften(byte[] out, int width, int height) {
		int[] soft = new int[Math.max(width, height)];
		for (int pass = 0; pass < 2; pass++) {
			int lines = pass == 0 ? height : width;
			int length = pass == 0 ? width : height;
			int step = (pass == 0 ? 1 : width) * 2;
			for (int one = 0; one < lines; one++) {
				int first = (pass == 0 ? one * width : one) * 2;
				for (int at = 0; at < length; at++) {
					soft[at] = out[first + at * step] & 255;
				}
				for (int at = 0; at < length; at++) {
					int before = soft[at > 0 ? at - 1 : 0];
					int after = soft[at + 1 < length ? at + 1 : length - 1];
					out[first + at * step] = (byte) ((before + 2 * soft[at] + after + 2) / 4);
				}
			}
		}
	}
}
