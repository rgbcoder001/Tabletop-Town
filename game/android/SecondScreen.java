package org.tabletoptown;

import android.app.Activity;
import android.app.Presentation;
import android.content.Context;
import android.graphics.PixelFormat;
import android.graphics.Point;
import android.hardware.display.DisplayManager;
import android.opengl.EGL14;
import android.opengl.EGLConfig;
import android.opengl.EGLContext;
import android.opengl.EGLDisplay;
import android.opengl.EGLSurface;
import android.opengl.GLES30;
import android.os.Bundle;
import android.view.Display;
import android.view.MotionEvent;
import android.view.Surface;
import android.view.SurfaceHolder;
import android.view.SurfaceView;
import android.view.View;
import android.view.WindowManager;
import java.util.ArrayList;

/**
 * Shows one of Godot's pictures on a second screen and collects the touches there.
 * scripts/duo.gd loads it. Build it again with android/build.sh after a change.
 * draw() runs on Godot's drawing thread, everything about windows on Android's own.
 */
public class SecondScreen {
	private static Activity app;
	private static volatile Presentation window;
	private static volatile Surface surface;      // where to draw; null while there is none
	private static volatile int shownOn = -1;
	private static volatile String trouble = "";
	private static final ArrayList<Float> touches = new ArrayList<>();
	private static Surface drawnTo;
	private static EGLSurface target;
	private static EGLContext madeFor;
	private static int frame = 0;

	/** Comes first. Everything is static: Godot can call the methods of a class it loaded itself, but not hold an object of it. */
	public static void begin(Activity activity) {
		app = activity;
	}

	private static DisplayManager screens() {
		return (DisplayManager) app.getSystemService(Context.DISPLAY_SERVICE);
	}

	private static Display other() {
		int mine = app.getWindowManager().getDefaultDisplay().getDisplayId();
		for (Display d : screens().getDisplays(DisplayManager.DISPLAY_CATEGORY_PRESENTATION))
			if (d.getDisplayId() != mine && d.getState() != Display.STATE_OFF) return d;
		// Started on the second screen, the first one is the other, and it isn't in that list
		if (mine != Display.DEFAULT_DISPLAY) return screens().getDisplay(Display.DEFAULT_DISPLAY);
		return null;
	}

	/** "id,width,height,name" of the screen the game isn't on, or "". */
	public static String find() {
		try {
			Display d = other();
			if (d == null) return "";
			Point p = new Point();
			d.getRealSize(p);
			return d.getDisplayId() + "," + p.x + "," + p.y + "," + d.getName();
		} catch (Exception e) {
			trouble = e.toString();
			return "";
		}
	}

	public static String trouble() {
		String t = trouble;
		trouble = "";
		return t;
	}

	public static void open() {
		app.runOnUiThread(new Runnable() {
			@Override public void run() {
				try {
					show();
				} catch (Exception e) {      // the screen can vanish at any moment
					trouble = e.toString();
					hide();
				}
			}
		});
	}

	public static void close() {
		app.runOnUiThread(new Runnable() {
			@Override public void run() {
				hide();
			}
		});
	}

	private static void hide() {
		surface = null;
		shownOn = -1;
		Presentation w = window;
		window = null;
		if (w != null) {
			try {
				w.dismiss();
			} catch (Exception e) {
				trouble = e.toString();
			}
		}
	}

	private static void show() {
		Display d = other();
		if (d == null || app.isFinishing()) return;
		if (window != null && window.isShowing() && shownOn == d.getDisplayId()) return;
		hide();
		Presentation w = new Presentation(app, d, android.R.style.Theme_Black_NoTitleBar_Fullscreen);
		// Controllers and keyboards stay with the game's own window
		w.getWindow().addFlags(WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE | WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON
				| WindowManager.LayoutParams.FLAG_LAYOUT_NO_LIMITS | WindowManager.LayoutParams.FLAG_FULLSCREEN);
		w.setCancelable(false);
		SurfaceView view = new SurfaceView(w.getContext());
		view.setSystemUiVisibility(View.SYSTEM_UI_FLAG_IMMERSIVE_STICKY | View.SYSTEM_UI_FLAG_FULLSCREEN | View.SYSTEM_UI_FLAG_HIDE_NAVIGATION
				| View.SYSTEM_UI_FLAG_LAYOUT_FULLSCREEN | View.SYSTEM_UI_FLAG_LAYOUT_HIDE_NAVIGATION | View.SYSTEM_UI_FLAG_LAYOUT_STABLE);
		view.getHolder().setFormat(PixelFormat.RGBA_8888);
		view.getHolder().addCallback(new SurfaceHolder.Callback() {
			@Override public void surfaceCreated(SurfaceHolder h) {
				surface = h.getSurface();
			}
			@Override public void surfaceChanged(SurfaceHolder h, int format, int width, int height) {
				surface = h.getSurface();
			}
			@Override public void surfaceDestroyed(SurfaceHolder h) {
				if (surface == h.getSurface()) surface = null;
			}
		});
		view.setOnTouchListener(new View.OnTouchListener() {
			@Override public boolean onTouch(View v, MotionEvent e) {
				collect(v, e);
				return true;
			}
		});
		w.setContentView(view);
		w.show();
		window = w;
		shownOn = d.getDisplayId();
	}

	private static void collect(View v, MotionEvent e) {
		int what = e.getActionMasked();
		synchronized (touches) {
			if (touches.size() > 4000) touches.clear();
			if (what == MotionEvent.ACTION_MOVE) {
				for (int i = 0; i < e.getPointerCount(); i++) add(v, e, i, 1);
			} else if (what == MotionEvent.ACTION_DOWN || what == MotionEvent.ACTION_POINTER_DOWN) {
				add(v, e, e.getActionIndex(), 0);
			} else if (what == MotionEvent.ACTION_UP || what == MotionEvent.ACTION_POINTER_UP) {
				add(v, e, e.getActionIndex(), 2);
			} else if (what == MotionEvent.ACTION_CANCEL) {
				for (int i = 0; i < e.getPointerCount(); i++) add(v, e, i, 3);
			}
		}
	}

	private static void add(View v, MotionEvent e, int i, int what) {
		touches.add((float) what);
		touches.add((float) e.getPointerId(i));
		touches.add(e.getX(i) / Math.max(v.getWidth(), 1));
		touches.add(e.getY(i) / Math.max(v.getHeight(), 1));
	}

	/** Four numbers for each touch since last time: 0 down, 1 move, 2 up, 3 cancelled; finger; x and y from 0 to 1. */
	public static String touched() {
		synchronized (touches) {
			if (touches.isEmpty()) return "";
			StringBuilder out = new StringBuilder();
			for (Float f : touches) out.append(out.length() > 0 ? "," : "").append(f);
			touches.clear();
			return out.toString();
		}
	}

	/**
	 * Draws part of a texture over the whole second screen: "texture,x,y,width,height" in pixels from the top left.
	 * Words in and words out, because numbers and yes or no don't reach a script unharmed this way. Says "ok" if it worked.
	 */
	public static String draw(String what) {
		String[] part = what.split(",");
		int texture = Integer.parseInt(part[0]), x = Integer.parseInt(part[1]), y = Integer.parseInt(part[2]);
		int w = Integer.parseInt(part[3]), h = Integer.parseInt(part[4]);
		Surface to = surface;
		EGLDisplay egl = EGL14.eglGetCurrentDisplay();
		EGLContext context = EGL14.eglGetCurrentContext();
		EGLSurface mainDraw = EGL14.eglGetCurrentSurface(EGL14.EGL_DRAW), mainRead = EGL14.eglGetCurrentSurface(EGL14.EGL_READ);
		if (EGL14.EGL_NO_CONTEXT.equals(context)) return "no context";
		if (to != drawnTo || !context.equals(madeFor)) {
			if (target != null) EGL14.eglDestroySurface(egl, target);
			target = null;
			drawnTo = null;
			if (!context.equals(madeFor)) frame = 0;      // belonged to the old context
			madeFor = context;
		}
		if (to == null || !to.isValid()) return "no screen yet";
		if (target == null) {
			int[] id = new int[1], n = new int[1];
			EGL14.eglQueryContext(egl, context, EGL14.EGL_CONFIG_ID, id, 0);
			EGLConfig[] config = new EGLConfig[1];
			EGL14.eglChooseConfig(egl, new int[] { EGL14.EGL_CONFIG_ID, id[0], EGL14.EGL_NONE }, 0, config, 0, 1, n, 0);
			if (n[0] < 1) {
				trouble = "no config " + EGL14.eglGetError();
				return "failed";
			}
			EGLSurface made = EGL14.eglCreateWindowSurface(egl, config[0], to, new int[] { EGL14.EGL_NONE }, 0);
			if (made == null || EGL14.EGL_NO_SURFACE.equals(made)) {
				trouble = "no surface " + EGL14.eglGetError();
				return "failed";
			}
			target = made;
			drawnTo = to;
		}
		int[] was = new int[2], size = new int[2];
		GLES30.glGetIntegerv(GLES30.GL_READ_FRAMEBUFFER_BINDING, was, 0);
		GLES30.glGetIntegerv(GLES30.GL_DRAW_FRAMEBUFFER_BINDING, was, 1);
		boolean clipped = GLES30.glIsEnabled(GLES30.GL_SCISSOR_TEST);
		if (!EGL14.eglMakeCurrent(egl, target, target, context)) {
			trouble = "not current " + EGL14.eglGetError();
			EGL14.eglMakeCurrent(egl, mainDraw, mainRead, context);
			EGL14.eglDestroySurface(egl, target);
			target = null;
			drawnTo = null;
			return "failed";
		}
		EGL14.eglSwapInterval(egl, 0);      // the game's own screen sets the pace
		EGL14.eglQuerySurface(egl, target, EGL14.EGL_WIDTH, size, 0);
		EGL14.eglQuerySurface(egl, target, EGL14.EGL_HEIGHT, size, 1);
		if (frame == 0) {
			int[] made = new int[1];
			GLES30.glGenFramebuffers(1, made, 0);
			frame = made[0];
		}
		GLES30.glDisable(GLES30.GL_SCISSOR_TEST);
		GLES30.glBindFramebuffer(GLES30.GL_READ_FRAMEBUFFER, frame);
		GLES30.glFramebufferTexture2D(GLES30.GL_READ_FRAMEBUFFER, GLES30.GL_COLOR_ATTACHMENT0, GLES30.GL_TEXTURE_2D, texture, 0);
		GLES30.glBindFramebuffer(GLES30.GL_DRAW_FRAMEBUFFER, 0);
		// Godot's pictures start at the top, a window of OpenGL at the bottom
		GLES30.glBlitFramebuffer(x, y, x + w, y + h, 0, size[1], size[0], 0, GLES30.GL_COLOR_BUFFER_BIT, GLES30.GL_LINEAR);
		int error = GLES30.glGetError();
		if (error != 0) trouble = "blit " + error;
		boolean good = EGL14.eglSwapBuffers(egl, target);
		if (!good) trouble = "swap " + EGL14.eglGetError();
		GLES30.glBindFramebuffer(GLES30.GL_READ_FRAMEBUFFER, 0);
		EGL14.eglMakeCurrent(egl, mainDraw, mainRead, context);
		GLES30.glBindFramebuffer(GLES30.GL_READ_FRAMEBUFFER, was[0]);
		GLES30.glBindFramebuffer(GLES30.GL_DRAW_FRAMEBUFFER, was[1]);
		if (clipped) GLES30.glEnable(GLES30.GL_SCISSOR_TEST);
		if (!good) {
			EGL14.eglDestroySurface(egl, target);
			target = null;
			drawnTo = null;
		}
		return good ? "ok" : "failed";
	}
}
