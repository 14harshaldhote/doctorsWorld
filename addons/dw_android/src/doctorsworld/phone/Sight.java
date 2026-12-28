package doctorsworld.phone;

import android.Manifest;
import android.app.Activity;
import android.content.Context;
import android.content.SharedPreferences;
import android.content.pm.PackageManager;
import android.opengl.EGL14;
import android.opengl.EGLConfig;
import android.opengl.EGLContext;
import android.opengl.EGLDisplay;
import android.opengl.EGLSurface;
import android.opengl.GLES11Ext;
import android.opengl.GLES20;
import android.os.Handler;
import android.os.HandlerThread;
import android.os.Process;
import android.os.SystemClock;
import android.util.Log;
import android.util.Size;
import android.view.Surface;
import com.google.ar.core.Anchor;
import com.google.ar.core.ArCoreApk;
import com.google.ar.core.CameraConfig;
import com.google.ar.core.CameraConfigFilter;
import com.google.ar.core.Config;
import com.google.ar.core.Frame;
import com.google.ar.core.Pose;
import com.google.ar.core.Session;
import com.google.ar.core.exceptions.UnavailableException;
import com.google.ar.core.exceptions.UnavailableUserDeclinedInstallationException;
import java.util.EnumSet;

/**
 * The phone's camera and its place in the room, on Android: what
 * addons/dw_table/table_ios.cpp is on an iPhone. While the game asks for it,
 * this runs Google's room finder (ARCore) and hands the game each camera
 * picture with the phone's place when it was taken (Page writes them down).
 * Nothing is kept: every picture is written over the last one in a single
 * temporary file, which is deleted when the camera is put away.
 *
 * The game's orders are the same as to an iPhone:
 *
 * <pre>
 * DW1 look WIDTH HEIGHT SCALE X Y Z FILE    find a table
 * DW1 again ...                             the same, and forget the room first
 * DW1 on WIDTH HEIGHT SCALE X Y Z FILE      found: hold on to that spot
 * DW1 off
 * </pre>
 *
 * and so are the states it answers with: "unsupported", "off", "asking",
 * "denied", "looking" and "seeing". A phone that Google's finder doesn't
 * know is "unsupported" and gets the drawn rooms.
 *
 * All of it happens on a thread of its own with a (hidden) drawing surface,
 * which ARCore wants for its pictures. The game never waits for it.
 */
final class Sight {
	static final int ASKED = 7302;
	private static final String TAG = "DoctorsWorld";
	/** How long the camera keeps the room after "off" (milliseconds). */
	private static final long KEEP_FOR = 3000;

	private final PhonePlugin phone;
	private final Handler hand;
	private volatile String state = "unsupported";

	// Everything from here on belongs to the camera's own thread.
	private Session session;
	private boolean running;
	private boolean wanted;
	private boolean visible = true;
	private boolean asking;
	private boolean installing;
	private boolean finding;
	private boolean easy;
	private boolean measuring;
	private int shrink = 1;
	private int width;
	private int height;
	private int turned = -1;
	private final float[] putAt = new float[3];
	private Anchor held;
	private int texture;
	private EGLDisplay display = EGL14.EGL_NO_DISPLAY;
	private EGLContext drawing = EGL14.EGL_NO_CONTEXT;
	private EGLSurface surface = EGL14.EGL_NO_SURFACE;
	private long lastTime;
	private long handedTime;
	private int wrong;
	private final Page page;
	private final Runnable round = this::look;
	private final Runnable putAway = this::end;

	Sight(PhonePlugin phone) {
		this.phone = phone;
		HandlerThread thread = new HandlerThread("dw_sight", Process.THREAD_PRIORITY_DISPLAY);
		thread.start();
		hand = new Handler(thread.getLooper());
		page = new Page(phone.activity().getApplicationContext());
		hand.post(() -> ask(0));
	}

	String state() {
		return state;
	}

	/** The number of the newest picture. The file's first part is written in here, so the game never reads half of one. */
	String newest() {
		return page.publish();
	}

	void obey(final String order) {
		// A "no" from the last time may be a yes by now, and the game reads
		// the state right after this.
		if (state.equals("denied") && !order.equals("DW1 off") && mayAsk()) {
			state = "off";
		}
		hand.post(() -> carryOut(order));
	}

	void answered(final boolean yes) {
		hand.post(() -> {
			asking = false;
			if (!yes) {
				state = "denied";
			} else if (wanted) {
				begin();
			}
		});
	}

	void away() {
		hand.post(() -> {
			visible = false;
			pause();
		});
	}

	void back() {
		hand.post(() -> {
			visible = true;
			if (wanted && !asking) {
				begin();
			} else if (state.equals("unsupported")) {
				ask(0);
			}
		});
	}

	// --- Whether this phone can -----------------------------------------------------

	/** The answer may have to be looked up by Google's own app: it is asked again until there is one. */
	private void ask(final int times) {
		ArCoreApk.Availability can;
		try {
			can = ArCoreApk.getInstance().checkAvailability(context());
		} catch (RuntimeException error) {
			Log.w(TAG, "no room finder", error);
			return;
		}
		if (can.isSupported()) {
			if (state.equals("unsupported")) {
				state = "off";
			}
		} else if (can.isTransient() && times < 40) {
			hand.postDelayed(() -> ask(times + 1), 250);
		}
	}

	private Context context() {
		return phone.activity().getApplicationContext();
	}

	// --- Orders -----------------------------------------------------------------------

	private void carryOut(String order) {
		if (state.equals("unsupported")) {
			return;
		}
		String[] words = order.split(" ", 9);
		boolean afresh = words.length == 9 && words[1].equals("again");
		boolean lookForOne = afresh || words.length == 9 && words[1].equals("look");
		if (words.length == 9 && (lookForOne || words[1].equals("on"))) {
			page.open(words[8]);
			wanted = true;
			boolean moved = finding && !lookForOne;
			finding = lookForOne;
			width = Integer.parseInt(words[2]);
			height = Integer.parseInt(words[3]);
			int scale = Integer.parseInt(words[4]);
			for (int axis = 0; axis < 3; axis++) {
				putAt[axis] = Integer.parseInt(words[5 + axis]) / 1000.0f;
			}
			shrink = scale >= 2 ? 2 : 1;
			easy = scale >= 3;
			turned = -1;
			hand.removeCallbacks(putAway);
			if (afresh) {
				end();
			}
			begin();
			if (finding) {
				letGo();
			} else if (moved || held == null) {
				takeHold();
			}
			return;
		}
		// Off. The camera keeps the room for a moment: from one scene to the
		// next it would have to find every table and floor all over again.
		wanted = false;
		letGo();
		page.close();
		hand.removeCallbacks(round);
		hand.postDelayed(putAway, KEEP_FOR);
		state = "off";
	}

	/** True with leave to use the camera, or before anybody has been asked. */
	private boolean mayAsk() {
		return context().checkSelfPermission(Manifest.permission.CAMERA) == PackageManager.PERMISSION_GRANTED
				|| !kept().getBoolean("asked", false);
	}

	private SharedPreferences kept() {
		return context().getSharedPreferences("dw_sight", Context.MODE_PRIVATE);
	}

	/** Asks for the camera the first time, and for Google's room finder if it isn't on the phone yet; then starts. */
	private void begin() {
		if (!visible) {
			return;
		}
		final Activity activity = phone.activity();
		if (activity.checkSelfPermission(Manifest.permission.CAMERA) != PackageManager.PERMISSION_GRANTED) {
			if (kept().getBoolean("asked", false)) {
				state = "denied";
			} else if (!asking) {
				asking = true;
				state = "asking";
				kept().edit().putBoolean("asked", true).apply();
				activity.runOnUiThread(() -> activity.requestPermissions(new String[] { Manifest.permission.CAMERA }, ASKED));
			}
			return;
		}
		if (session == null) {
			ArCoreApk.Availability can = ArCoreApk.getInstance().checkAvailability(activity);
			if (can != ArCoreApk.Availability.SUPPORTED_INSTALLED) {
				install(activity);
				return;
			}
			try {
				start(activity);
			} catch (UnavailableException | RuntimeException error) {
				Log.w(TAG, "the camera didn't start", error);
				close();
				state = "unsupported";
				return;
			}
		}
		if (!running) {
			try {
				settle();
				session.resume();
				running = true;
			} catch (Exception error) {
				// Another app has the camera, most likely.
				Log.w(TAG, "the camera is busy", error);
				state = "denied";
				return;
			}
		} else {
			settle();
		}
		if (state.equals("off") || state.equals("asking") || state.equals("denied")) {
			state = "looking";
		}
		hand.removeCallbacks(round);
		hand.post(round);
	}

	/** Google's own "install this first" page. The answer is there when the game is back in front. */
	private void install(final Activity activity) {
		state = "asking";
		final boolean first = !installing;
		installing = true;
		activity.runOnUiThread(() -> {
			boolean ready = false;
			boolean no = false;
			try {
				ready = ArCoreApk.getInstance().requestInstall(activity, first) == ArCoreApk.InstallStatus.INSTALLED;
			} catch (UnavailableUserDeclinedInstallationException error) {
				no = true;
			} catch (UnavailableException | RuntimeException error) {
				Log.w(TAG, "the room finder can't be installed", error);
				no = true;
			}
			final boolean refused = no;
			final boolean there = ready;
			hand.post(() -> {
				if (refused) {
					installing = false;
					state = "denied";
				} else if (there) {
					installing = false;
					if (wanted) {
						begin();
					}
				}
			});
		});
	}

	// --- Starting and stopping -----------------------------------------------------------

	private void start(Activity activity) throws UnavailableException {
		if (drawing == EGL14.EGL_NO_CONTEXT) {
			openSurface();
		}
		session = new Session(activity);
		session.setCameraConfig(pictureKind());
		session.setCameraTextureName(texture);
		lastTime = 0;
		handedTime = 0;
		wrong = 0;
		turned = -1;
		page.start();
	}

	/** A picture as big as the screen can show, or a smaller one for a phone that is old or hot. */
	private CameraConfig pictureKind() {
		CameraConfigFilter filter = new CameraConfigFilter(session).setTargetFps(EnumSet.of(CameraConfig.TargetFps.TARGET_FPS_30));
		CameraConfig best = session.getCameraConfig();
		int most = shrink == 1 ? 1920 : 1280;
		int got = 0;
		for (CameraConfig one : session.getSupportedCameraConfigs(filter)) {
			Size size = one.getImageSize();
			if (one.getFacingDirection() == CameraConfig.FacingDirection.BACK && size.getWidth() <= most && size.getWidth() > got) {
				got = size.getWidth();
				best = one;
			}
		}
		return best;
	}

	/**
	 * What the finder looks for. It goes on measuring once the model has
	 * been put down, because its first idea of a floor is often a hand's
	 * breadth out. A phone that is too hot or too old stops measuring then.
	 */
	private void settle() {
		boolean planes = finding || !easy;
		if (running && planes == measuring) {
			return;
		}
		measuring = planes;
		Config config = new Config(session);
		config.setUpdateMode(Config.UpdateMode.BLOCKING);
		config.setFocusMode(Config.FocusMode.AUTO);
		config.setPlaneFindingMode(planes ? Config.PlaneFindingMode.HORIZONTAL_AND_VERTICAL : Config.PlaneFindingMode.DISABLED);
		config.setLightEstimationMode(Config.LightEstimationMode.AMBIENT_INTENSITY);
		boolean deep = !easy && session.isDepthModeSupported(Config.DepthMode.AUTOMATIC);
		config.setDepthMode(deep ? Config.DepthMode.AUTOMATIC : Config.DepthMode.DISABLED);
		page.deep = deep;
		session.configure(config);
	}

	private void pause() {
		hand.removeCallbacks(round);
		if (session != null && running) {
			session.pause();
		}
		running = false;
	}

	private void end() {
		pause();
		letGo();
		close();
	}

	private void close() {
		if (session != null) {
			session.close();
			session = null;
		}
		running = false;
		page.stop();
	}

	private void letGo() {
		if (held != null) {
			held.detach();
			held = null;
		}
		page.letGo();
	}

	/** Marks the spot the model was put down on: the finder moves the mark along whenever it corrects its idea of the room. */
	private void takeHold() {
		letGo();
		if (session == null || !running) {
			return;
		}
		try {
			held = session.createAnchor(Pose.makeTranslation(putAt));
		} catch (RuntimeException error) {
			held = null; // It has lost itself for a moment: tried again with the next picture.
		}
	}

	// --- One picture -----------------------------------------------------------------------

	private void look() {
		if (!wanted || !running || session == null) {
			return;
		}
		hand.post(round);
		try {
			Frame frame = session.update();
			long time = frame.getTimestamp();
			// With "easy" at most 30 a second, evenly.
			if (time == 0 || time == lastTime || easy && time - handedTime < 25000000L) {
				return;
			}
			lastTime = time;
			handedTime = time;
			int now = phone.activity().getWindowManager().getDefaultDisplay().getRotation();
			if (now != turned) {
				turned = now;
				session.setDisplayGeometry(now, width, height);
				return; // This picture was still meant for the other way up.
			}
			if (!finding && held == null) {
				takeHold();
			}
			boolean sure = page.write(session, frame, finding, held, shrink, easy, turned == Surface.ROTATION_270, width, height);
			state = sure ? "seeing" : "looking";
			wrong = 0;
		} catch (Exception error) {
			Log.w(TAG, "a picture went wrong", error);
			if (++wrong > 30) {
				end();
				state = "denied";
			} else {
				SystemClock.sleep(30);
			}
		}
	}

	/** One point of a surface nobody sees, and the texture the camera fills. */
	private void openSurface() {
		display = EGL14.eglGetDisplay(EGL14.EGL_DEFAULT_DISPLAY);
		int[] version = new int[2];
		EGL14.eglInitialize(display, version, 0, version, 1);
		int[] wish = { EGL14.EGL_RENDERABLE_TYPE, EGL14.EGL_OPENGL_ES2_BIT, EGL14.EGL_SURFACE_TYPE, EGL14.EGL_PBUFFER_BIT,
			EGL14.EGL_RED_SIZE, 8, EGL14.EGL_GREEN_SIZE, 8, EGL14.EGL_BLUE_SIZE, 8, EGL14.EGL_NONE };
		EGLConfig[] configs = new EGLConfig[1];
		int[] count = new int[1];
		EGL14.eglChooseConfig(display, wish, 0, configs, 0, 1, count, 0);
		drawing = EGL14.eglCreateContext(display, configs[0], EGL14.EGL_NO_CONTEXT, new int[] { EGL14.EGL_CONTEXT_CLIENT_VERSION, 2,
			EGL14.EGL_NONE }, 0);
		surface = EGL14.eglCreatePbufferSurface(display, configs[0], new int[] { EGL14.EGL_WIDTH, 1, EGL14.EGL_HEIGHT, 1, EGL14.EGL_NONE }, 0);
		if (!EGL14.eglMakeCurrent(display, surface, surface, drawing)) {
			throw new IllegalStateException("no surface: " + EGL14.eglGetError());
		}
		int[] name = new int[1];
		GLES20.glGenTextures(1, name, 0);
		texture = name[0];
		GLES20.glBindTexture(GLES11Ext.GL_TEXTURE_EXTERNAL_OES, texture);
	}
}
