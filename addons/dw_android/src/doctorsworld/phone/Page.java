package doctorsworld.phone;

import android.content.Context;
import android.content.Intent;
import android.content.IntentFilter;
import android.media.Image;
import android.os.BatteryManager;
import android.os.Build;
import android.os.Handler;
import android.os.HandlerThread;
import android.os.PowerManager;
import android.os.SystemClock;
import android.util.Log;
import com.google.ar.core.Anchor;
import com.google.ar.core.Camera;
import com.google.ar.core.CameraIntrinsics;
import com.google.ar.core.Coordinates2d;
import com.google.ar.core.DepthPoint;
import com.google.ar.core.Frame;
import com.google.ar.core.HitResult;
import com.google.ar.core.LightEstimate;
import com.google.ar.core.Plane;
import com.google.ar.core.Point;
import com.google.ar.core.PointCloud;
import com.google.ar.core.Pose;
import com.google.ar.core.Session;
import com.google.ar.core.Trackable;
import com.google.ar.core.TrackingState;
import com.google.ar.core.exceptions.NotYetAvailableException;
import java.io.File;
import java.io.IOException;
import java.io.RandomAccessFile;
import java.nio.ByteBuffer;
import java.nio.ByteOrder;
import java.nio.FloatBuffer;
import java.nio.IntBuffer;
import java.nio.MappedByteBuffer;
import java.nio.channels.FileChannel;
import java.util.List;

/**
 * Writes down what the camera sees and where the phone is, in the one file
 * the game reads (TableLink in game/core/table_link.gd). It looks exactly as
 * an iPhone writes it: "Header", "Room" and "Front" in
 * addons/dw_table/table_ios.cpp say what is where.
 *
 * The file has room for two pictures. The next one is always written into
 * the half that the game isn't reading, and its first part only when the
 * game asks for the newest number (publish), on the game's own thread: so a
 * picture and its place are always from the same moment.
 */
final class Page {
	private static final String TAG = "DoctorsWorld";
	private static final int MAGIC = 0x31545744;
	private static final int HEADER = 256;
	private static final int ROOM = 10336;
	private static final int BEFORE = HEADER + ROOM;
	private static final int FLATS = 24;
	private static final int EDGE = 12;
	private static final int POINTS = 400;
	private static final int SEEN = 8;
	private static final int FRONT = 96;
	/** What stands in front is marked on a sheet at most this wide. */
	private static final int SHEET = 320;
	private static final int SHEET_ROOM = SHEET * SHEET * 2;

	private final Context context;
	private final Finder finder;
	boolean deep;

	// The file. "lock" keeps the game's thread and the camera's apart.
	private final Object lock = new Object();
	private String path = "";
	private RandomAccessFile file;
	private MappedByteBuffer shared;
	private int half;
	private int published;
	private byte[] ready;
	private int readyHalf;
	private byte[] readyFront;
	private int fronts;
	private long number;
	private String newest = "";

	// The camera's own thread only.
	private final ByteBuffer page = ByteBuffer.allocate(BEFORE).order(ByteOrder.LITTLE_ENDIAN);
	private final float[] view = new float[16];
	private final float[] lens = new float[16];
	private final float[] crop = new float[6];
	private float heightThere;
	private boolean heightKnown;
	private int sinceMeasured;
	private int sinceRoom;
	private int sincePhone;
	private int rooms;
	private int heat;
	private float battery = -1.0f;
	private byte[] lineOne = new byte[0];
	private byte[] lineTwo = new byte[0];
	private byte[] lineOut = new byte[0];

	// The flat things and points, for the sums (Things).
	private float[] corner = new float[0];
	private int[] corners = new int[0];
	private boolean[] upright = new boolean[0];
	private float[] loose = new float[0];

	// People, cats and dogs. "seen" belongs to whoever holds "lock".
	private boolean looking;
	private double nextLook;
	private final ByteBuffer small = ByteBuffer.allocateDirect(Finder.SIDE * Finder.SIDE * 3).order(ByteOrder.nativeOrder());
	private int round;
	private Finder.Found[] seen = new Finder.Found[0];
	private final float[] seenView = new float[16];
	private final float[] seenCrop = new float[6];
	private int looked;

	// What stands in front: worked out on a thread of its own. "things"
	// belongs to that thread, the rest to whoever holds "lock".
	private final Handler thinker;
	private Things things = new Things();
	private boolean thinking;
	private double lastThought;
	private double lastTook;
	private final float[] thoughtView = new float[16];

	Page(Context context) {
		this.context = context;
		finder = new Finder(context);
		HandlerThread thread = new HandlerThread("dw_thinker", android.os.Process.THREAD_PRIORITY_DEFAULT);
		thread.start();
		thinker = new Handler(thread.getLooper());
	}

	private static double seconds() {
		return SystemClock.elapsedRealtimeNanos() / 1e9;
	}

	// --- The file -------------------------------------------------------------------

	void open(String to) {
		if (!to.equals(path)) {
			close();
			path = to;
		}
	}

	/** Nothing is read any more from here on. */
	void close() {
		synchronized (lock) {
			ready = null;
			readyFront = null;
			shared = null;
			newest = "";
			if (file != null) {
				try {
					file.close();
				} catch (IOException error) {
					Log.w(TAG, "the file stays open", error);
				}
				file = null;
				if (!new File(path).delete()) {
					Log.w(TAG, "the last picture is still there");
				}
			}
			half = 0;
		}
	}

	private boolean room(int bytes) throws IOException {
		if (shared != null && half == bytes) {
			return true;
		}
		String to = path;
		close();
		if (to.isEmpty()) {
			return false;
		}
		synchronized (lock) {
			file = new RandomAccessFile(to, "rw");
			long all = BEFORE + bytes * 2L + FRONT + SHEET_ROOM;
			file.setLength(all);
			shared = file.getChannel().map(FileChannel.MapMode.READ_WRITE, 0, all);
			shared.order(ByteOrder.LITTLE_ENDIAN);
			half = bytes;
			published = 0;
		}
		return true;
	}

	/** Called by the game, before it reads: puts the newest first part in place. */
	String publish() {
		synchronized (lock) {
			if (ready != null && shared != null) {
				if (readyFront != null) {
					fronts++;
					at(shared, BEFORE + half * 2).put(readyFront);
					shared.putInt(BEFORE + half * 2, fronts);
					readyFront = null;
				}
				at(shared, 0).put(ready);
				shared.putInt(232, fronts);
				published = readyHalf;
				ready = null;
				number++;
				newest = String.format(java.util.Locale.ROOT, "%010d", number);
			}
			return newest;
		}
	}

	private static ByteBuffer at(ByteBuffer of, int place) {
		ByteBuffer out = of.duplicate();
		out.limit(out.capacity());
		out.position(place);
		return out;
	}

	void start() {
		thinker.post(() -> things = new Things());
		sinceRoom = 0;
		sincePhone = 0;
		nextLook = 0.0;
		lastThought = 0.0;
		corner = new float[0];
		corners = new int[0];
		upright = new boolean[0];
		loose = new float[0];
		synchronized (lock) {
			round++;
			seen = new Finder.Found[0];
			looking = false;
		}
		for (int index = HEADER; index < BEFORE; index += 4) {
			page.putInt(index, 0);
		}
	}

	void stop() {
		synchronized (lock) {
			round++;
			looking = false;
		}
		finder.rest();
		close();
	}

	void letGo() {
		heightKnown = false;
		sinceMeasured = 0;
	}

	// --- One picture -------------------------------------------------------------------

	/** Writes down one picture and all that goes with it. Returns whether the phone is sure where it is. */
	boolean write(Session session, Frame frame, boolean finding, Anchor held, int shrink, boolean easy, boolean flipped, int width, int height)
			throws IOException {
		Camera camera = frame.getCamera();
		boolean sure = camera.getTrackingState() == TrackingState.TRACKING;
		try (Image picture = frame.acquireCameraImage()) {
			int wide = picture.getWidth() / shrink & ~1;
			int high = picture.getHeight() / shrink & ~1;
			int bytes = wide * high + wide / 2 * (high / 2) * 2;
			if (!room(bytes)) {
				return sure;
			}
			int slot;
			synchronized (lock) {
				ready = null; // The game never saw it: written over.
				slot = 1 - published;
			}
			copy(picture, shrink, wide, high, BEFORE + bytes * slot);
			head(session, frame, camera, sure, finding, held, wide, high, slot, width, height);
			look(picture, camera, sure, easy);
		} catch (NotYetAvailableException error) {
			return sure; // The first pictures come a moment later.
		}
		if (sure && deep && !finding && held != null && held.getTrackingState() == TrackingState.TRACKING) {
			think(frame, camera, held, easy, flipped);
		}
		synchronized (lock) {
			somebody();
			ready = page.array().clone();
			readyHalf = page.getInt(208);
		}
		return sure;
	}

	private void head(Session session, Frame frame, Camera camera, boolean sure, boolean finding, Anchor held, int wide, int high, int slot,
			int width, int height) {
		page.putInt(0, MAGIC);
		page.putInt(4, (int) number + 1);
		page.putInt(8, wide);
		page.putInt(12, high);
		page.putInt(16, wide / 2);
		page.putInt(20, high / 2);
		page.putInt(24, sure ? 2 : 0);
		camera.getViewMatrix(view, 0);
		camera.getProjectionMatrix(lens, 0, 0.01f, 100.0f);
		cropOf(frame);
		for (int index = 0; index < 16; index++) {
			page.putFloat(32 + index * 4, view[index]);
			page.putFloat(96 + index * 4, lens[index]);
		}
		for (int index = 0; index < 6; index++) {
			page.putFloat(160 + index * 4, crop[index]);
		}
		int found = 0;
		int known = 0;
		float turn = 0.0f;
		float[] spot = new float[3];
		if (finding) {
			found = sure ? findSpot(frame, width, height, spot) : 0;
		} else if (held != null && held.getTrackingState() == TrackingState.TRACKING) {
			known |= 1;
			Pose place = held.getPose();
			place.getTranslation(spot, 0);
			float[] back = place.getZAxis();
			turn = (float) Math.atan2(back[0], back[2]);
			if (sure && sinceMeasured++ % 10 == 0) {
				measureHeight(frame, spot);
			}
		}
		if (!finding && heightKnown) {
			known |= 2;
		}
		page.putInt(28, found);
		for (int axis = 0; axis < 3; axis++) {
			page.putFloat(184 + axis * 4, spot[axis]);
		}
		page.putFloat(196, turn);
		page.putFloat(200, heightThere);
		page.putInt(204, known);
		page.putInt(208, slot);
		page.putInt(236, 2);
		light(frame);
		if (sure && sinceRoom++ % 15 == 0) {
			noteRoom(session, frame, camera.getPose());
		}
		if (sincePhone++ % 30 == 0) {
			notePhone();
		}
		page.putFloat(HEADER + 20, battery);
		page.putInt(HEADER + 24, heat);
	}

	/** From the picture to the screen, as shares of both: the finder says it the other way round. */
	private void cropOf(Frame frame) {
		float[] corners = { 0.0f, 0.0f, 1.0f, 0.0f, 0.0f, 1.0f };
		float[] to = new float[6];
		frame.transformCoordinates2d(Coordinates2d.VIEW_NORMALIZED, corners, Coordinates2d.IMAGE_NORMALIZED, to);
		turnRound(to[2] - to[0], to[3] - to[1], to[4] - to[0], to[5] - to[1], to[0], to[1], crop);
	}

	/** The way back of "x across (a, b) and y across (c, d) from (e, f)". */
	static void turnRound(float a, float b, float c, float d, float e, float f, float[] out) {
		float size = a * d - b * c;
		if (Math.abs(size) < 1e-6f) {
			return; // Keeps the last one.
		}
		out[0] = d / size;
		out[1] = -b / size;
		out[2] = -c / size;
		out[3] = a / size;
		out[4] = (c * f - d * e) / size;
		out[5] = (b * e - a * f) / size;
	}

	/** The table under the middle of the screen: one that is measured (2), or a guess (1). 0 for neither. */
	private static int findSpot(Frame frame, int width, int height, float[] spot) {
		int best = 0;
		for (HitResult hit : frame.hitTest(width / 2.0f, height / 2.0f)) {
			Trackable on = hit.getTrackable();
			Pose place = hit.getHitPose();
			int got = 0;
			if (on instanceof Plane && ((Plane) on).getType() == Plane.Type.HORIZONTAL_UPWARD_FACING) {
				got = ((Plane) on).isPoseInPolygon(place) ? 2 : ((Plane) on).isPoseInExtents(place) ? 1 : 0;
			} else if (on instanceof DepthPoint || on instanceof Point
					&& ((Point) on).getOrientationMode() == Point.OrientationMode.ESTIMATED_SURFACE_NORMAL) {
				got = place.getYAxis()[1] > 0.9f ? 1 : 0;
			}
			if (got > best) {
				best = got;
				place.getTranslation(spot, 0);
			}
		}
		return best;
	}

	/** How high the table or floor is under the mark: straight down, and of everything flat there the nearest. */
	private void measureHeight(Frame frame, float[] at) {
		final float reach = 0.35f;
		float about = heightKnown ? heightThere : at[1];
		float nearest = reach;
		List<HitResult> hits = frame.hitTest(new float[] { at[0], at[1] + reach, at[2] }, 0, new float[] { 0.0f, -1.0f, 0.0f }, 0);
		for (HitResult hit : hits) {
			Trackable on = hit.getTrackable();
			if (!(on instanceof Plane) || ((Plane) on).getType() != Plane.Type.HORIZONTAL_UPWARD_FACING
					|| !((Plane) on).isPoseInPolygon(hit.getHitPose())) {
				continue;
			}
			float y = hit.getHitPose().ty();
			if (Math.abs(y - about) < nearest) {
				nearest = Math.abs(y - about);
				heightThere = y;
				heightKnown = true;
			}
		}
	}

	/** About 1000 and 6500 in an ordinary room, as an iPhone says it. */
	private void light(Frame frame) {
		LightEstimate light = frame.getLightEstimate();
		float bright = 1000.0f;
		float warm = 6500.0f;
		if (light.getState() == LightEstimate.State.VALID) {
			float[] colour = new float[4];
			light.getColorCorrection(colour, 0);
			// 0.466 is a middling grey.
			bright = 1000.0f * colour[3] / 0.466f;
			if (colour[0] > 0.05f && colour[2] > 0.05f) {
				warm = (float) Math.max(2500.0, Math.min(9000.0, 6500.0 * Math.pow(colour[2] / colour[0], 0.8)));
			}
		}
		page.putFloat(248, bright);
		page.putFloat(252, warm);
	}

	// --- The picture itself ----------------------------------------------------------------

	private void copy(Image picture, int shrink, int wide, int high, int place) {
		Image.Plane[] planes = picture.getPlanes();
		if (lineOut.length < wide) {
			lineOne = new byte[wide * 2 * shrink + 4];
			lineTwo = new byte[wide * 2 * shrink + 4];
			lineOut = new byte[wide + 4];
		}
		ByteBuffer to = at(shared, place);
		bright(planes[0], shrink, wide, high, to);
		colour(planes[1], planes[2], shrink, wide / 2, high / 2, to);
		// How bright it is and how much there is to see, from a few thousand
		// of its points. A finger over the camera leaves neither.
		double all = 0.0;
		double squares = 0.0;
		int count = 0;
		for (int y = 8; y < high; y += 16) {
			for (int x = 8; x < wide; x += 16) {
				double one = (shared.get(place + y * wide + x) & 255) / 255.0;
				all += one;
				squares += one * one;
				count++;
			}
		}
		double middle = all / Math.max(count, 1);
		page.putFloat(212, (float) middle);
		page.putFloat(216, (float) Math.sqrt(Math.max(0.0, squares / Math.max(count, 1) - middle * middle)));
	}

	private void bright(Image.Plane plane, int shrink, int wide, int high, ByteBuffer to) {
		ByteBuffer from = plane.getBuffer().duplicate();
		int row = plane.getRowStride();
		for (int y = 0; y < high; y++) {
			if (shrink == 1) {
				from.limit(y * row + wide);
				from.position(y * row);
				to.put(from);
				continue;
			}
			read(from, y * 2 * row, lineOne, wide * 2);
			read(from, (y * 2 + 1) * row, lineTwo, wide * 2);
			for (int x = 0; x < wide; x++) {
				int left = x * 2;
				lineOut[x] = (byte) (((lineOne[left] & 255) + (lineOne[left + 1] & 255) + (lineTwo[left] & 255) + (lineTwo[left + 1] & 255) + 2) >> 2);
			}
			to.put(lineOut, 0, wide);
		}
	}

	/** Blue and red side by side, as an iPhone has them, however this phone keeps them. */
	private void colour(Image.Plane blue, Image.Plane red, int shrink, int wide, int high, ByteBuffer to) {
		ByteBuffer blues = blue.getBuffer().duplicate();
		ByteBuffer reds = red.getBuffer().duplicate();
		int row = blue.getRowStride();
		int step = blue.getPixelStride();
		int redRow = red.getRowStride();
		int redStep = red.getPixelStride();
		int length = wide * shrink;
		for (int y = 0; y < high; y++) {
			read(blues, y * shrink * row, lineOne, (length - 1) * step + 1);
			read(reds, y * shrink * redRow, lineTwo, (length - 1) * redStep + 1);
			if (shrink == 1) {
				for (int x = 0; x < wide; x++) {
					lineOut[x * 2] = lineOne[x * step];
					lineOut[x * 2 + 1] = lineTwo[x * redStep];
				}
			} else {
				for (int x = 0; x < wide; x++) {
					lineOut[x * 2] = (byte) (((lineOne[x * 2 * step] & 255) + (lineOne[(x * 2 + 1) * step] & 255) + 1) >> 1);
					lineOut[x * 2 + 1] = (byte) (((lineTwo[x * 2 * redStep] & 255) + (lineTwo[(x * 2 + 1) * redStep] & 255) + 1) >> 1);
				}
			}
			to.put(lineOut, 0, wide * 2);
		}
	}

	private static void read(ByteBuffer from, int place, byte[] into, int count) {
		from.limit(from.capacity());
		from.position(place);
		from.get(into, 0, Math.min(count, from.remaining()));
	}

	// --- The room ------------------------------------------------------------------------------

	/** The outline of every flat thing that is measured, the nearest first when there are too many, and the loose points. */
	private void noteRoom(Session session, Frame frame, Pose eye) {
		float[] away = new float[FLATS];
		float[][] outlines = new float[FLATS][];
		boolean[] walls = new boolean[FLATS];
		int flats = 0;
		for (Plane plane : session.getAllTrackables(Plane.class)) {
			if (plane.getTrackingState() != TrackingState.TRACKING || plane.getSubsumedBy() != null
					|| plane.getType() == Plane.Type.HORIZONTAL_DOWNWARD_FACING || Math.min(plane.getExtentX(), plane.getExtentZ()) < 0.15f) {
				continue;
			}
			FloatBuffer outline = plane.getPolygon();
			int count = outline.remaining() / 2;
			if (count < 3) {
				continue;
			}
			Pose middle = plane.getCenterPose();
			float far = (float) Math.sqrt(square(middle.tx() - eye.tx()) + square(middle.ty() - eye.ty()) + square(middle.tz() - eye.tz()))
					- (plane.getExtentX() + plane.getExtentZ()) / 4.0f;
			int slot = flats;
			if (slot == FLATS) {
				slot = 0;
				for (int other = 1; other < FLATS; other++) {
					slot = away[other] > away[slot] ? other : slot;
				}
				if (away[slot] <= far) {
					continue;
				}
			} else {
				flats++;
			}
			away[slot] = far;
			walls[slot] = plane.getType() == Plane.Type.VERTICAL;
			int kept = Math.min(count, EDGE);
			outlines[slot] = new float[kept * 3];
			for (int index = 0; index < kept; index++) {
				int from = count <= EDGE ? index : index * count / EDGE;
				float[] place = middle.transformPoint(new float[] { outline.get(from * 2), 0.0f, outline.get(from * 2 + 1) });
				System.arraycopy(place, 0, outlines[slot], index * 3, 3);
			}
		}
		int all = 0;
		corners = new int[flats];
		upright = new boolean[flats];
		for (int index = 0; index < flats; index++) {
			corners[index] = outlines[index].length / 3;
			upright[index] = walls[index];
			all += outlines[index].length;
			int place = HEADER + 288 + index * (8 + EDGE * 12);
			page.putInt(place, walls[index] ? 2 : 1);
			page.putInt(place + 4, corners[index]);
			for (int part = 0; part < outlines[index].length; part++) {
				page.putFloat(place + 8 + part * 4, outlines[index][part]);
			}
		}
		corner = new float[all];
		all = 0;
		for (int index = 0; index < flats; index++) {
			System.arraycopy(outlines[index], 0, corner, all, outlines[index].length);
			all += outlines[index].length;
		}
		page.putInt(HEADER, ++rooms);
		page.putInt(HEADER + 4, flats);
		try (PointCloud cloud = frame.acquirePointCloud()) {
			FloatBuffer points = cloud.getPoints();
			IntBuffer names = cloud.getIds();
			int count = names.remaining();
			int some = Math.min(count, POINTS);
			loose = new float[some * 3];
			for (int index = 0; index < some; index++) {
				int from = count <= POINTS ? index : (int) ((long) index * count / POINTS);
				for (int axis = 0; axis < 3; axis++) {
					loose[index * 3 + axis] = points.get(from * 4 + axis);
					page.putFloat(HEADER + 3936 + index * 12 + axis * 4, loose[index * 3 + axis]);
				}
				page.putInt(HEADER + 8736 + index * 4, names.get(from));
			}
			page.putInt(HEADER + 8, some);
		}
	}

	private static float square(float one) {
		return one * one;
	}

	/** The battery, and how hot the phone is: 0 fine to 3 far too hot. */
	private void notePhone() {
		Intent said = context.registerReceiver(null, new IntentFilter(Intent.ACTION_BATTERY_CHANGED));
		int level = said == null ? -1 : said.getIntExtra(BatteryManager.EXTRA_LEVEL, -1);
		int full = said == null ? 0 : said.getIntExtra(BatteryManager.EXTRA_SCALE, 100);
		battery = level >= 0 && full > 0 ? (float) level / full : -1.0f;
		if (Build.VERSION.SDK_INT >= 29) {
			int now = ((PowerManager) context.getSystemService(Context.POWER_SERVICE)).getCurrentThermalStatus();
			heat = now >= PowerManager.THERMAL_STATUS_CRITICAL ? 3 : now == PowerManager.THERMAL_STATUS_SEVERE ? 2
					: now == PowerManager.THERMAL_STATUS_MODERATE ? 1 : 0;
		} else {
			int tenths = said == null ? 0 : said.getIntExtra(BatteryManager.EXTRA_TEMPERATURE, 0);
			heat = tenths >= 480 ? 3 : tenths >= 450 ? 2 : tenths >= 410 ? 1 : 0;
		}
	}

	// --- People, cats and dogs -------------------------------------------------------------------

	/** A few times a second, off this thread. The finder only says that somebody is there and where in the picture. */
	private void look(Image picture, Camera camera, boolean sure, boolean easy) {
		double now = seconds();
		final int mine;
		synchronized (lock) {
			if (looking || now < nextLook) {
				return;
			}
			looking = true;
			mine = round;
		}
		shrinkFor(picture, small);
		final float[] from = view.clone();
		final float[] onto = crop.clone();
		final double most = easy ? 5.0 : 3.0;
		finder.look(small, (somebody, took) -> {
			synchronized (lock) {
				if (mine != round) {
					return;
				}
				seen = somebody;
				System.arraycopy(from, 0, seenView, 0, 16);
				System.arraycopy(onto, 0, seenCrop, 0, 6);
				looked++;
				looking = false;
				// An older phone looks less often, so the game never waits for it.
				nextLook = seconds() + Math.max(0.18, took * most);
			}
		});
	}

	/** The whole picture on the finder's small square, in red, green and blue. */
	private static void shrinkFor(Image picture, ByteBuffer out) {
		Image.Plane[] planes = picture.getPlanes();
		ByteBuffer brights = planes[0].getBuffer();
		ByteBuffer blues = planes[1].getBuffer();
		ByteBuffer reds = planes[2].getBuffer();
		int row = planes[0].getRowStride();
		int colourRow = planes[1].getRowStride();
		int step = planes[1].getPixelStride();
		int redRow = planes[2].getRowStride();
		int redStep = planes[2].getPixelStride();
		int side = Finder.SIDE;
		out.rewind();
		for (int y = 0; y < side; y++) {
			int fromY = y * picture.getHeight() / side;
			for (int x = 0; x < side; x++) {
				int fromX = x * picture.getWidth() / side;
				int bright = brights.get(fromY * row + fromX) & 255;
				int blue = (blues.get(fromY / 2 * colourRow + fromX / 2 * step) & 255) - 128;
				int red = (reds.get(fromY / 2 * redRow + fromX / 2 * redStep) & 255) - 128;
				out.put(whole(bright + 1.402f * red));
				out.put(whole(bright - 0.344f * blue - 0.714f * red));
				out.put(whole(bright + 1.772f * blue));
			}
		}
	}

	private static byte whole(float one) {
		return (byte) Math.max(0, Math.min(255, Math.round(one)));
	}

	/** Who was found, on the screen. Called with the lock held. */
	private void somebody() {
		int count = Math.min(seen.length, SEEN);
		page.putInt(HEADER + 12, count);
		page.putInt(HEADER + 16, looked);
		for (int index = 0; index < 16; index++) {
			page.putFloat(HEADER + 32 + index * 4, seenView[index]);
		}
		for (int index = 0; index < count; index++) {
			Finder.Found one = seen[index];
			float[] c = seenCrop;
			float ax = c[0] * one.left + c[2] * one.top + c[4];
			float ay = c[1] * one.left + c[3] * one.top + c[5];
			float bx = c[0] * one.right + c[2] * one.bottom + c[4];
			float by = c[1] * one.right + c[3] * one.bottom + c[5];
			int place = HEADER + 96 + index * 24;
			page.putInt(place, one.kind);
			page.putFloat(place + 4, one.sure);
			page.putFloat(place + 8, Math.min(ax, bx));
			page.putFloat(place + 12, Math.min(ay, by));
			page.putFloat(place + 16, Math.abs(bx - ax));
			page.putFloat(place + 20, Math.abs(by - ay));
		}
	}

	// --- What stands in front ------------------------------------------------------------------------

	/** Reads the phone's own depth picture, a few times a second, and marks the things that stand in front of the ward. */
	private void think(Frame frame, Camera camera, Anchor held, boolean easy, boolean flipped) {
		final double now = seconds();
		final int mine;
		synchronized (lock) {
			if (thinking || heat >= 3 || now < lastThought + pauseAfter(easy)) {
				return;
			}
			mine = round;
		}
		final Things.Ask ask = new Things.Ask();
		try (Image depth = frame.acquireDepthImage16Bits()) {
			int wide = depth.getWidth();
			int high = depth.getHeight();
			int step = Math.max(1, (wide + SHEET - 1) / SHEET);
			int times = wide * 2 <= SHEET ? 2 : 1;
			ask.width = wide / step * times;
			ask.height = high / step * times;
			if (ask.height > SHEET) {
				return;
			}
			ask.near = nearness(depth, step, times, ask.width, ask.height, flipped);
		} catch (NotYetAvailableException error) {
			return; // It needs the phone to move a little first.
		}
		CameraIntrinsics whole = camera.getTextureIntrinsics();
		int[] size = whole.getImageDimensions();
		float across = (float) ask.width / size[0];
		float down = (float) ask.height / size[1];
		ask.lens[0] = whole.getFocalLength()[0] * across;
		ask.lens[1] = whole.getFocalLength()[1] * down;
		ask.lens[2] = whole.getPrincipalPoint()[0] * across;
		ask.lens[3] = whole.getPrincipalPoint()[1] * down;
		if (flipped) {
			ask.lens[2] = ask.width - ask.lens[2];
			ask.lens[3] = ask.height - ask.lens[3];
		}
		System.arraycopy(view, 0, ask.view, 0, 16);
		ask.point = loose;
		ask.corner = corner;
		ask.corners = corners;
		ask.upright = upright;
		held.getPose().getTranslation(ask.spot, 0);
		ask.spot[1] = heightKnown ? heightThere : ask.spot[1];
		thinking = true;
		System.arraycopy(view, 0, thoughtView, 0, 16);
		thinker.post(() -> {
			byte[] front = null;
			try {
				front = marked(ask);
			} catch (RuntimeException error) {
				Log.w(TAG, "nothing can be said about this picture", error);
			}
			synchronized (lock) {
				if (front != null && mine == round) {
					readyFront = front;
				}
				thinking = false;
				lastThought = seconds();
				lastTook = lastThought - now;
			}
		});
	}

	/** The marks with what goes before them in the file ("Front"), or null when there is no telling. */
	private byte[] marked(Things.Ask ask) {
		byte[] marks = new byte[ask.width * ask.height * 2];
		int found = things.find(ask, marks);
		if (found < 0) {
			return null;
		}
		ByteBuffer front = ByteBuffer.allocate(FRONT + marks.length).order(ByteOrder.LITTLE_ENDIAN);
		front.putInt(4, ask.width);
		front.putInt(8, ask.height);
		front.putInt(12, found);
		for (int index = 0; index < 4; index++) {
			front.putFloat(16 + index * 4, ask.lens[index]);
		}
		for (int index = 0; index < 16; index++) {
			front.putFloat(32 + index * 4, ask.view[index]);
		}
		System.arraycopy(marks, 0, front.array(), FRONT, marks.length);
		return front.array();
	}

	/** Often while the phone is moved about, now and then while it is held still, seldom when it is hot. */
	private double pauseAfter(boolean easy) {
		float moved = 0.0f;
		for (int index = 0; index < 16; index++) {
			moved = Math.max(moved, Math.abs(view[index] - thoughtView[index]));
		}
		double least = moved > 0.015f ? 0.1 : 0.3;
		least = easy || heat >= 2 ? Math.max(least, 0.35) : least;
		return Math.max(least, lastTook * (easy ? 4.0 : 2.0));
	}

	/**
	 * One over the metres, a point each. The depth picture is small: twice as
	 * many points are made of it in between, only from neighbours that say
	 * about the same, so that a mug keeps its edge.
	 */
	static float[] nearness(Image depth, int step, int times, int width, int height, boolean flipped) {
		Image.Plane plane = depth.getPlanes()[0];
		java.nio.ShortBuffer from = plane.getBuffer().order(ByteOrder.nativeOrder()).asShortBuffer();
		int row = plane.getRowStride() / 2;
		int wide = width / times;
		int high = height / times;
		float[] rough = new float[wide * high];
		for (int y = 0; y < high; y++) {
			for (int x = 0; x < wide; x++) {
				int millimetres = from.get(y * step * row + x * step) & 0xFFFF;
				int to = flipped ? (high - 1 - y) * wide + wide - 1 - x : y * wide + x;
				rough[to] = millimetres > 0 ? 1000.0f / millimetres : 0.0f;
			}
		}
		return times == 1 ? rough : between(rough, wide, high, width, height);
	}

	static float[] between(float[] rough, int wide, int high, int width, int height) {
		float[] out = new float[width * height];
		for (int y = 0; y < height; y++) {
			float downTo = Math.max(0.0f, Math.min(high - 1.001f, (y + 0.5f) * high / height - 0.5f));
			int top = (int) downTo;
			float down = downTo - top;
			for (int x = 0; x < width; x++) {
				float acrossTo = Math.max(0.0f, Math.min(wide - 1.001f, (x + 0.5f) * wide / width - 0.5f));
				int left = (int) acrossTo;
				float across = acrossTo - left;
				int at = top * wide + left;
				float nearest = rough[(down > 0.5f ? at + wide : at) + (across > 0.5f ? 1 : 0)];
				float sum = 0.0f;
				float all = 0.0f;
				for (int corner = 0; corner < 4; corner++) {
					float one = rough[at + (corner & 1) + (corner >> 1) * wide];
					if (Math.abs(one - nearest) <= 0.06f * nearest) {
						float weight = ((corner & 1) == 0 ? 1.0f - across : across) * (corner < 2 ? 1.0f - down : down) + 1e-4f;
						sum += one * weight;
						all += weight;
					}
				}
				out[y * width + x] = all > 0.0f ? sum / all : nearest;
			}
		}
		return out;
	}
}
