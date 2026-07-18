# Native Camera App Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build `cam`, a native Vala/GTK4/libadwaita camera app for the Getac V110 G3 that shows a live preview from either of its two built-in cameras, switches between them via button or keystroke, and saves photos to `~/Pictures`.

**Architecture:** A single GTK4/libadwaita executable (`cam`) built with Meson. GStreamer handles all camera I/O: `v4l2src ! videoconvert ! tee` fans out to a `gtk4paintablesink` (rendered live in a `GtkPicture`) and, on demand, a `valve ! jpegenc ! filesink` branch for still capture. Pure logic (filename generation, camera labeling) lives in small standalone files with GLib.Test unit tests; GStreamer/GTK wiring is verified manually on-device, per the design spec.

**Tech Stack:** Vala 0.56, GTK4 (4.22), libadwaita 1.9, GStreamer 1.28 (`v4l2src`, `videoconvert`, `tee`, `valve`, `jpegenc`, `filesink`, `gtk4paintablesink`), Meson/Ninja build.

## Global Constraints

- Application ID: `org.brucevanhorn.Cam`. Installed binary name: `cam` (must be on `PATH` after install).
- Direct V4L2 device access only — no Flatpak packaging, no camera portal, no PipeWire portal negotiation (spec: personal, non-sandboxed app).
- Cameras are discovered at runtime (never hardcode `/dev/video0`/`/dev/video2`) and labeled "Camera 1", "Camera 2", ... in discovery order.
- Photos save to the user's XDG Pictures directory (fallback `~/Pictures` if unset) as `IMG_YYYYMMDD_HHMMSS.jpg`, using the local time of capture.
- v1 scope is stills only — no video recording, no QR/barcode detection (the pipeline's `tee` structure is intentionally left easy to extend with a detection branch later, but no such branch is built now).
- No settings/preferences UI, no editing, no multi-shot/burst, no accounts.

---

## Task 1: Install system build dependencies

**Files:** None (system package installation only).

**Interfaces:** None — this task only ensures the toolchain used by every later task is present.

- [ ] **Step 1: Install build tools and development headers**

```bash
sudo apt update
sudo apt install -y meson ninja-build valac pkgconf \
  libgtk-4-dev libadwaita-1-dev \
  libgstreamer1.0-dev libgstreamer-plugins-base1.0-dev \
  gstreamer1.0-plugins-base gstreamer1.0-plugins-good \
  gstreamer1.0-gtk4
```

`tee`, `valve`, and `filesink` ship in GStreamer core (`libgstreamer1.0-0`, pulled in automatically as a dependency of `libgstreamer1.0-dev`). `videoconvert` comes from `gstreamer1.0-plugins-base`. `v4l2src` and `jpegenc` come from `gstreamer1.0-plugins-good`. `gtk4paintablesink` comes from `gstreamer1.0-gtk4`.

- [ ] **Step 2: Verify the toolchain**

Run:
```bash
valac --version
meson --version
ninja --version
pkg-config --modversion gtk4 libadwaita-1 gstreamer-1.0 gstreamer-video-1.0
```
Expected: each prints a version number with no errors (`valac` reports `Vala 0.56.x`, `gtk4` reports `4.22.x`, `libadwaita-1` reports `1.9.x`).

- [ ] **Step 3: Verify the GStreamer elements the app needs are available**

Run:
```bash
gst-inspect-1.0 v4l2src | head -1
gst-inspect-1.0 videoconvert | head -1
gst-inspect-1.0 tee | head -1
gst-inspect-1.0 valve | head -1
gst-inspect-1.0 jpegenc | head -1
gst-inspect-1.0 filesink | head -1
gst-inspect-1.0 gtk4paintablesink | head -1
```
Expected: every command prints `Factory Details:` (not `No such element or plugin`). Before installing `gstreamer1.0-gtk4`, `gtk4paintablesink` was the one missing element — confirm it's found now.

No commit needed — this task changes system packages, not repository files.

---

## Task 2: Project scaffolding

**Files:**
- Create: `meson.build`
- Create: `src/meson.build`
- Create: `src/main.vala`
- Create: `src/application.vala`
- Create: `src/window.vala`
- Create: `data/meson.build`
- Create: `tests/meson.build`

**Interfaces:**
- Produces: `Cam.Application` (an `Adw.Application` subclass), `Cam.Window` (an `Adw.ApplicationWindow` subclass) — both extended by later tasks. `int main(string[] args)` entry point.

- [ ] **Step 1: Create the top-level Meson project file**

`meson.build`:
```meson
project('cam', 'vala', 'c',
  version: '0.1.0',
  default_options: ['warning_level=2', 'c_std=gnu11'],
)

gtk_dep = dependency('gtk4')
adwaita_dep = dependency('libadwaita-1')
gst_dep = dependency('gstreamer-1.0')
gst_video_dep = dependency('gstreamer-video-1.0')
glib_dep = dependency('glib-2.0')
gobject_dep = dependency('gobject-2.0')

subdir('src')
subdir('data')
subdir('tests')
```

- [ ] **Step 2: Create the minimal application and window classes**

`src/main.vala`:
```vala
int main (string[] args) {
    Gst.init (ref args);
    var app = new Cam.Application ();
    return app.run (args);
}
```

`src/application.vala`:
```vala
namespace Cam {
    public class Application : Adw.Application {
        public Application () {
            Object (
                application_id: "org.brucevanhorn.Cam",
                flags: ApplicationFlags.FLAGS_NONE
            );
        }

        protected override void activate () {
            var window = new Cam.Window (this);
            window.present ();
        }
    }
}
```

`src/window.vala`:
```vala
namespace Cam {
    public class Window : Adw.ApplicationWindow {
        public Window (Adw.Application app) {
            Object (
                application: app,
                title: "Camera",
                default_width: 900,
                default_height: 640
            );

            var header = new Adw.HeaderBar ();
            var toolbar_view = new Adw.ToolbarView ();
            toolbar_view.add_top_bar (header);
            toolbar_view.set_content (new Gtk.Label ("Camera starting..."));

            set_content (toolbar_view);
        }
    }
}
```

- [ ] **Step 3: Wire up the build for `src/`, `data/`, and `tests/`**

`src/meson.build`:
```meson
cam_sources = files(
  'main.vala',
  'application.vala',
  'window.vala',
)

executable('cam', cam_sources,
  dependencies: [gtk_dep, adwaita_dep, gst_dep, gst_video_dep, glib_dep, gobject_dep],
  install: true,
)
```

`data/meson.build`:
```meson
# Populated in the ".desktop entry + install" task.
```

`tests/meson.build`:
```meson
# Populated in the "PhotoNaming" task.
```

- [ ] **Step 4: Build and run**

Run:
```bash
meson setup build
meson compile -C build
./build/src/cam
```
Expected: `meson compile` succeeds with no errors; a window titled "Camera" opens showing the text "Camera starting...". Close the window to exit.

- [ ] **Step 5: Commit**

```bash
git add meson.build src/meson.build src/main.vala src/application.vala src/window.vala data/meson.build tests/meson.build
git commit -m "Scaffold GTK4/libadwaita app skeleton with Meson build"
```

---

## Task 3: Photo filename generation

**Files:**
- Create: `src/photo_naming.vala`
- Modify: `tests/meson.build`
- Test: `tests/test_photo_naming.vala`

**Interfaces:**
- Consumes: nothing beyond GLib/GObject.
- Produces: `Cam.PhotoNaming.generate_filename (DateTime timestamp) -> string`, `Cam.PhotoNaming.photos_directory () -> string`. Both used by `CameraManager.capture_photo()` in Task 7.

- [ ] **Step 1: Write the failing tests**

`tests/test_photo_naming.vala`:
```vala
void test_generate_filename_basic () {
    var tz = new TimeZone.local ();
    var dt = new DateTime (tz, 2026, 7, 17, 14, 5, 9.0);
    string result = Cam.PhotoNaming.generate_filename (dt);
    assert (result == "IMG_20260717_140509.jpg");
}

void test_generate_filename_pads_single_digits () {
    var tz = new TimeZone.local ();
    var dt = new DateTime (tz, 2026, 1, 2, 3, 4, 5.0);
    string result = Cam.PhotoNaming.generate_filename (dt);
    assert (result == "IMG_20260102_030405.jpg");
}

int main (string[] args) {
    Test.init (ref args);
    Test.add_func ("/photo-naming/basic", test_generate_filename_basic);
    Test.add_func ("/photo-naming/pads-single-digits", test_generate_filename_pads_single_digits);
    return Test.run ();
}
```

`tests/meson.build`:
```meson
test_photo_naming = executable('test-photo-naming',
  ['test_photo_naming.vala', '../src/photo_naming.vala'],
  dependencies: [glib_dep, gobject_dep],
  install: false,
)
test('photo-naming', test_photo_naming)
```

- [ ] **Step 2: Run the test to verify it fails to build**

Run: `meson compile -C build`
Expected: FAIL — `src/photo_naming.vala` does not exist yet (`Cam.PhotoNaming` unresolved).

- [ ] **Step 3: Implement `PhotoNaming`**

`src/photo_naming.vala`:
```vala
namespace Cam {
    public class PhotoNaming : GLib.Object {
        public static string generate_filename (DateTime timestamp) {
            return "IMG_%04d%02d%02d_%02d%02d%02d.jpg".printf (
                timestamp.get_year (),
                timestamp.get_month (),
                timestamp.get_day_of_month (),
                timestamp.get_hour (),
                timestamp.get_minute (),
                timestamp.get_second ()
            );
        }

        public static string photos_directory () {
            string? dir = Environment.get_user_special_dir (UserDirectory.PICTURES);
            if (dir != null) {
                return dir;
            }
            return Path.build_filename (Environment.get_home_dir (), "Pictures");
        }
    }
}
```

Also add it to the app's own source list so the executable keeps building:

Modify `src/meson.build`'s `cam_sources` to add `'photo_naming.vala',` as a new line inside the `files(...)` call.

- [ ] **Step 4: Run the tests to verify they pass**

Run:
```bash
meson compile -C build
meson test -C build photo-naming -v
```
Expected: PASS — both `/photo-naming/basic` and `/photo-naming/pads-single-digits` succeed.

- [ ] **Step 5: Commit**

```bash
git add src/photo_naming.vala src/meson.build tests/meson.build tests/test_photo_naming.vala
git commit -m "Add photo filename generation with unit tests"
```

---

## Task 4: Camera device model and labeling

**Files:**
- Create: `src/camera_device.vala`
- Create: `src/camera_labeler.vala`
- Modify: `src/meson.build`
- Modify: `tests/meson.build`
- Test: `tests/test_camera_labeler.vala`

**Interfaces:**
- Produces: `Cam.CameraDevice` (read-only `path` and `label` string properties), `Cam.CameraLabeler.assign_labels (string[] paths) -> CameraDevice[]`. Used by `Cam.CameraManager` in Task 5.

- [ ] **Step 1: Write the failing tests**

`tests/test_camera_labeler.vala`:
```vala
void test_assign_labels_orders_sequentially () {
    string[] paths = { "/dev/video0", "/dev/video2" };
    Cam.CameraDevice[] devices = Cam.CameraLabeler.assign_labels (paths);

    assert (devices.length == 2);
    assert (devices[0].path == "/dev/video0");
    assert (devices[0].label == "Camera 1");
    assert (devices[1].path == "/dev/video2");
    assert (devices[1].label == "Camera 2");
}

void test_assign_labels_empty_input () {
    string[] paths = {};
    Cam.CameraDevice[] devices = Cam.CameraLabeler.assign_labels (paths);
    assert (devices.length == 0);
}

int main (string[] args) {
    Test.init (ref args);
    Test.add_func ("/camera-labeler/orders-sequentially", test_assign_labels_orders_sequentially);
    Test.add_func ("/camera-labeler/empty-input", test_assign_labels_empty_input);
    return Test.run ();
}
```

Modify `tests/meson.build`, adding below the existing `photo-naming` test:
```meson
test_camera_labeler = executable('test-camera-labeler',
  ['test_camera_labeler.vala', '../src/camera_labeler.vala', '../src/camera_device.vala'],
  dependencies: [glib_dep, gobject_dep],
  install: false,
)
test('camera-labeler', test_camera_labeler)
```

- [ ] **Step 2: Run the test to verify it fails to build**

Run: `meson compile -C build`
Expected: FAIL — `Cam.CameraDevice` and `Cam.CameraLabeler` don't exist yet.

- [ ] **Step 3: Implement `CameraDevice` and `CameraLabeler`**

`src/camera_device.vala`:
```vala
namespace Cam {
    public class CameraDevice : GLib.Object {
        public string path { get; construct; }
        public string label { get; construct; }

        public CameraDevice (string path, string label) {
            Object (path: path, label: label);
        }
    }
}
```

`src/camera_labeler.vala`:
```vala
namespace Cam {
    public class CameraLabeler : GLib.Object {
        public static CameraDevice[] assign_labels (string[] paths) {
            var devices = new CameraDevice[paths.length];
            for (int i = 0; i < paths.length; i++) {
                devices[i] = new CameraDevice (paths[i], "Camera %d".printf (i + 1));
            }
            return devices;
        }
    }
}
```

Modify `src/meson.build`'s `cam_sources`, adding `'camera_device.vala',` and `'camera_labeler.vala',`.

- [ ] **Step 4: Run the tests to verify they pass**

Run:
```bash
meson compile -C build
meson test -C build camera-labeler -v
```
Expected: PASS — both `/camera-labeler/orders-sequentially` and `/camera-labeler/empty-input` succeed.

- [ ] **Step 5: Commit**

```bash
git add src/camera_device.vala src/camera_labeler.vala src/meson.build tests/meson.build tests/test_camera_labeler.vala
git commit -m "Add camera device model and sequential labeling with unit tests"
```

---

## Task 5: Camera discovery, live pipeline, and preview wiring

**Files:**
- Create: `src/camera_discovery.vala`
- Create: `src/camera_manager.vala`
- Modify: `src/window.vala` (replace entire contents)
- Modify: `src/meson.build`

**Interfaces:**
- Consumes: `Cam.CameraLabeler.assign_labels` (Task 4), `Cam.PhotoNaming` (Task 3, not yet called but the manager will need it in Task 7).
- Produces: `Cam.CameraDiscovery.discover_capture_device_paths () -> string[]`; `Cam.CameraManager` with `devices` (`CameraDevice[]`), `current_index` (`int`), `has_cameras () -> bool`, `start ()`, and signals `preview_ready (Gdk.Paintable paintable)`, `pipeline_error (string message)` — all consumed by Tasks 6–8. `Cam.Window` now shows a live preview or an empty state.

This is the first task that touches real hardware, so this is where camera identity gets confirmed by eye (per the design spec — labels aren't assumed to map to a specific physical camera).

- [ ] **Step 1: Implement camera discovery**

`src/camera_discovery.vala`:
```vala
namespace Cam {
    public class CameraDiscovery : GLib.Object {
        public static string[] discover_capture_device_paths () {
            var monitor = new Gst.DeviceMonitor ();
            monitor.add_filter ("Video/Source", null);
            monitor.start ();

            var found = new GLib.List<string> ();
            foreach (Gst.Device device in monitor.get_devices ()) {
                Gst.Structure? props = device.get_properties ();
                if (props != null && props.has_field ("device.path")) {
                    string? path = props.get_string ("device.path");
                    if (path != null) {
                        found.append (path);
                    }
                }
            }

            monitor.stop ();

            var paths = new string[found.length ()];
            int i = 0;
            foreach (string path in found) {
                paths[i] = path;
                i++;
            }
            return paths;
        }
    }
}
```

- [ ] **Step 2: Implement the camera manager's pipeline lifecycle and live preview**

`src/camera_manager.vala`:
```vala
namespace Cam {
    public class CameraManager : GLib.Object {
        public signal void preview_ready (Gdk.Paintable paintable);
        public signal void pipeline_error (string message);
        public signal void photo_captured (string path);
        public signal void photo_capture_failed (string message);

        public CameraDevice[] devices { get; private set; }
        public int current_index { get; private set; default = 0; }

        private Gst.Pipeline? pipeline = null;
        private Gst.Element? capture_valve = null;
        private Gst.Element? capture_sink = null;
        private uint bus_watch_id = 0;

        public CameraManager () {
            devices = CameraLabeler.assign_labels (CameraDiscovery.discover_capture_device_paths ());
        }

        public bool has_cameras () {
            return devices.length > 0;
        }

        public void start () {
            if (!has_cameras ()) {
                return;
            }
            build_pipeline (devices[current_index].path);
        }

        private void build_pipeline (string device_path) {
            var src = Gst.ElementFactory.make ("v4l2src", "src");
            var convert = Gst.ElementFactory.make ("videoconvert", "convert");
            var tee = Gst.ElementFactory.make ("tee", "tee");

            var preview_queue = Gst.ElementFactory.make ("queue", "preview-queue");
            var preview_sink = Gst.ElementFactory.make ("gtk4paintablesink", "preview-sink");

            var capture_queue = Gst.ElementFactory.make ("queue", "capture-queue");
            var valve = Gst.ElementFactory.make ("valve", "capture-valve");
            var jpeg = Gst.ElementFactory.make ("jpegenc", "jpeg");
            var sink = Gst.ElementFactory.make ("filesink", "capture-sink");

            if (src == null || convert == null || tee == null ||
                preview_queue == null || preview_sink == null ||
                capture_queue == null || valve == null || jpeg == null || sink == null) {
                pipeline_error ("Failed to create GStreamer elements");
                return;
            }

            src.set_property ("device", device_path);
            valve.set_property ("drop", true);
            sink.set_property ("location", "/dev/null");

            pipeline = new Gst.Pipeline ("cam-pipeline");
            pipeline.add_many (src, convert, tee, preview_queue, preview_sink,
                capture_queue, valve, jpeg, sink);

            if (!src.link (convert) || !convert.link (tee)) {
                pipeline_error ("Failed to link camera source");
                return;
            }
            if (!tee.link (preview_queue) || !preview_queue.link (preview_sink)) {
                pipeline_error ("Failed to link preview branch");
                return;
            }
            if (!tee.link (capture_queue) || !capture_queue.link (valve) ||
                !valve.link (jpeg) || !jpeg.link (sink)) {
                pipeline_error ("Failed to link capture branch");
                return;
            }

            capture_valve = valve;
            capture_sink = sink;

            var bus = pipeline.get_bus ();
            bus_watch_id = bus.add_watch (Priority.DEFAULT, on_bus_message);

            pipeline.set_state (Gst.State.PLAYING);

            Value paintable_value = Value (typeof (Gdk.Paintable));
            preview_sink.get_property ("paintable", ref paintable_value);
            var paintable = (Gdk.Paintable) paintable_value.get_object ();
            if (paintable != null) {
                preview_ready (paintable);
            }
        }

        private bool on_bus_message (Gst.Bus bus, Gst.Message message) {
            if (message.type == Gst.MessageType.ERROR) {
                GLib.Error err;
                string debug_info;
                message.parse_error (out err, out debug_info);
                pipeline_error (err.message);
            }
            return true;
        }

        protected void teardown_pipeline () {
            if (pipeline == null) {
                return;
            }
            if (bus_watch_id != 0) {
                Source.remove (bus_watch_id);
                bus_watch_id = 0;
            }
            pipeline.set_state (Gst.State.NULL);
            pipeline = null;
            capture_valve = null;
            capture_sink = null;
        }
    }
}
```

- [ ] **Step 3: Wire the manager into the window with preview/empty states**

Replace the full contents of `src/window.vala`:
```vala
namespace Cam {
    public class Window : Adw.ApplicationWindow {
        protected CameraManager manager;
        protected Gtk.Stack content_stack;
        protected Gtk.Picture picture;

        public Window (Adw.Application app) {
            Object (
                application: app,
                title: "Camera",
                default_width: 900,
                default_height: 640
            );

            manager = new CameraManager ();
            manager.preview_ready.connect (on_preview_ready);
            manager.pipeline_error.connect (on_pipeline_error);

            build_ui ();

            if (!manager.has_cameras ()) {
                content_stack.set_visible_child_name ("empty");
            } else {
                content_stack.set_visible_child_name ("preview");
                manager.start ();
            }
        }

        protected virtual void build_ui () {
            var header = new Adw.HeaderBar ();
            var toolbar_view = new Adw.ToolbarView ();
            toolbar_view.add_top_bar (header);

            content_stack = new Gtk.Stack ();

            picture = new Gtk.Picture ();
            picture.set_content_fit (Gtk.ContentFit.COVER);
            content_stack.add_named (picture, "preview");

            var empty_state = new Adw.StatusPage ();
            empty_state.set_icon_name ("camera-disabled-symbolic");
            empty_state.set_title ("No Camera Found");
            empty_state.set_description ("Connect a camera to start taking photos.");
            content_stack.add_named (empty_state, "empty");

            var error_state = new Adw.StatusPage ();
            error_state.set_icon_name ("dialog-error-symbolic");
            error_state.set_title ("Camera Error");
            error_state.set_name ("error-status-page");
            content_stack.add_named (error_state, "error");

            toolbar_view.set_content (content_stack);
            set_content (toolbar_view);
        }

        protected virtual void on_preview_ready (Gdk.Paintable paintable) {
            picture.set_paintable (paintable);
            content_stack.set_visible_child_name ("preview");
        }

        protected virtual void on_pipeline_error (string message) {
            var error_page = (Adw.StatusPage) content_stack.get_child_by_name ("error");
            error_page.set_description (message);
            content_stack.set_visible_child_name ("error");
        }
    }
}
```

Modify `src/meson.build`'s `cam_sources`, adding `'camera_discovery.vala',` and `'camera_manager.vala',`.

- [ ] **Step 4: Build and manually verify live preview on the target device**

Run:
```bash
meson compile -C build
./build/src/cam
```
Expected: the window opens showing a live video feed (not the empty or error state). Note which physical camera you're looking at — this is "Camera 1" (the first device GStreamer's device monitor reported). Close and reopen a couple of times to confirm it reliably comes up live.

- [ ] **Step 5: Commit**

```bash
git add src/camera_discovery.vala src/camera_manager.vala src/window.vala src/meson.build
git commit -m "Discover cameras via GStreamer and show a live preview"
```

---

## Task 6: Camera switching

**Files:**
- Modify: `src/camera_manager.vala` (add `switch_camera ()`)
- Modify: `src/window.vala` (add switch button and keyboard shortcut)

**Interfaces:**
- Consumes: `CameraManager.devices`, `CameraManager.current_index`, `build_pipeline()`/`teardown_pipeline()` (Task 5, same file).
- Produces: `CameraManager.switch_camera ()` — consumed by the window's button and key handler added in this task.

- [ ] **Step 1: Add `switch_camera()` to `CameraManager`**

Modify `src/camera_manager.vala`: add this method to the `CameraManager` class, directly below `start ()`:
```vala
        public void switch_camera () {
            if (devices.length < 2) {
                return;
            }
            teardown_pipeline ();
            current_index = (current_index + 1) % devices.length;
            build_pipeline (devices[current_index].path);
        }
```

- [ ] **Step 2: Add a switch button and keyboard shortcut to the window**

Modify `src/window.vala`:

Add a field near `picture`:
```vala
        protected Gtk.Button switch_button;
```

In `build_ui ()`, after `content_stack.add_named (picture, "preview");`, wrap `picture` in an overlay and add the switch button:
```vala
            var overlay = new Gtk.Overlay ();
            overlay.set_child (picture);

            switch_button = new Gtk.Button ();
            switch_button.set_icon_name ("view-refresh-symbolic");
            switch_button.set_tooltip_text ("Switch camera");
            switch_button.add_css_class ("circular");
            switch_button.set_halign (Gtk.Align.END);
            switch_button.set_valign (Gtk.Align.START);
            switch_button.set_margin_top (12);
            switch_button.set_margin_end (12);
            switch_button.clicked.connect (() => manager.switch_camera ());
            overlay.add_overlay (switch_button);

            content_stack.add_named (overlay, "preview");
```
(This replaces the earlier `content_stack.add_named (picture, "preview");` line from Task 5 — `picture` is now wrapped in `overlay` before being added to the stack.)

At the end of the constructor, after the `if (!manager.has_cameras ())` block, add the keyboard shortcut and initial button sensitivity:
```vala
            switch_button.set_sensitive (manager.devices.length > 1);

            var key_controller = new Gtk.EventControllerKey ();
            key_controller.key_pressed.connect (on_key_pressed);
            add_controller (key_controller);
```

Add the key handler method to the class:
```vala
        protected virtual bool on_key_pressed (Gtk.EventControllerKey controller, uint keyval, uint keycode, Gdk.ModifierType state) {
            if (keyval == Gdk.Key.c || keyval == Gdk.Key.C) {
                manager.switch_camera ();
                return true;
            }
            return false;
        }
```

- [ ] **Step 3: Build and manually verify switching**

Run:
```bash
meson compile -C build
./build/src/cam
```
Expected: click the switch-camera button (top-right of the preview) — the feed changes to the second camera. Press `C` — it switches back. Confirm both directions work and the preview never goes blank during a switch for more than a brief flash.

- [ ] **Step 4: Commit**

```bash
git add src/camera_manager.vala src/window.vala
git commit -m "Add camera switching via button and C keyboard shortcut"
```

---

## Task 7: Photo capture

**Files:**
- Modify: `src/camera_manager.vala` (add `capture_photo ()`)
- Modify: `src/window.vala` (add shutter button, flash feedback, toasts)

**Interfaces:**
- Consumes: `Cam.PhotoNaming.generate_filename`/`photos_directory` (Task 3), `capture_valve`/`capture_sink` fields and `on_bus_message` (Task 5, same file).
- Produces: `CameraManager.capture_photo ()`, signals `photo_captured (string path)` and `photo_capture_failed (string message)` (already declared on the class in Task 5, unused until now).

- [ ] **Step 1: Route capture-branch errors to `photo_capture_failed` instead of the generic pipeline error**

Without this, a write failure (e.g. a read-only `~/Pictures`) would report through `pipeline_error` and replace the live preview with the full-screen error state — wrong for a single failed shot that shouldn't interrupt the live feed. Modify `on_bus_message` in `src/camera_manager.vala`, replacing its body:
```vala
        private bool on_bus_message (Gst.Bus bus, Gst.Message message) {
            if (message.type == Gst.MessageType.ERROR) {
                GLib.Error err;
                string debug_info;
                message.parse_error (out err, out debug_info);

                if (capture_sink != null && message.src == capture_sink) {
                    if (capture_valve != null) {
                        capture_valve.set_property ("drop", true);
                    }
                    photo_capture_failed (err.message);
                } else {
                    pipeline_error (err.message);
                }
            }
            return true;
        }
```

- [ ] **Step 2: Add `capture_photo()` to `CameraManager`**

Modify `src/camera_manager.vala`: add this method directly below `switch_camera ()`:
```vala
        public void capture_photo () {
            if (capture_valve == null || capture_sink == null) {
                photo_capture_failed ("Camera is not ready");
                return;
            }

            string dir = PhotoNaming.photos_directory ();
            if (DirUtils.create_with_parents (dir, 0755) != 0 && !FileUtils.test (dir, FileTest.IS_DIR)) {
                photo_capture_failed ("Could not create %s".printf (dir));
                return;
            }

            string filename = PhotoNaming.generate_filename (new DateTime.now_local ());
            string full_path = Path.build_filename (dir, filename);

            var valve = capture_valve;
            var sink = capture_sink;

            sink.set_state (Gst.State.NULL);
            sink.set_property ("location", full_path);
            sink.set_state (Gst.State.PLAYING);

            var sink_pad = sink.get_static_pad ("sink");
            sink_pad.add_probe (Gst.PadProbeType.BUFFER, (pad, info) => {
                Idle.add (() => {
                    valve.set_property ("drop", true);
                    photo_captured (full_path);
                    return false;
                });
                return Gst.PadProbeReturn.REMOVE;
            });

            valve.set_property ("drop", false);
        }
```

- [ ] **Step 3: Add a shutter button, flash feedback, and toasts to the window**

Modify `src/window.vala`:

Add fields near `switch_button`:
```vala
        protected Gtk.Revealer flash_revealer;
        protected Adw.ToastOverlay toast_overlay;
```

In the constructor, connect the two new manager signals alongside the existing ones:
```vala
            manager.photo_captured.connect (on_photo_captured);
            manager.photo_capture_failed.connect (on_photo_capture_failed);
```

In `build_ui ()`, add the shutter button and flash overlay to the same `overlay` used for the switch button (after `overlay.add_overlay (switch_button);`):
```vala
            var shutter_button = new Gtk.Button ();
            shutter_button.set_icon_name ("camera-photo-symbolic");
            shutter_button.set_tooltip_text ("Take photo");
            shutter_button.add_css_class ("circular");
            shutter_button.add_css_class ("suggested-action");
            shutter_button.set_halign (Gtk.Align.CENTER);
            shutter_button.set_valign (Gtk.Align.END);
            shutter_button.set_margin_bottom (24);
            shutter_button.clicked.connect (() => manager.capture_photo ());
            overlay.add_overlay (shutter_button);

            var flash = new Gtk.Box (Gtk.Orientation.HORIZONTAL, 0);
            flash.add_css_class ("cam-flash");
            flash_revealer = new Gtk.Revealer ();
            flash_revealer.set_child (flash);
            flash_revealer.set_transition_type (Gtk.RevealerTransitionType.CROSSFADE);
            flash_revealer.set_transition_duration (150);
            flash_revealer.set_reveal_child (false);
            overlay.add_overlay (flash_revealer);
```

Wrap the window content in a toast overlay. Replace the final line of `build_ui ()`, `set_content (toolbar_view);`, with:
```vala
            toast_overlay = new Adw.ToastOverlay ();
            toast_overlay.set_child (toolbar_view);
            set_content (toast_overlay);
```

Extend `on_key_pressed` to handle the shutter keys — replace its body with:
```vala
            if (keyval == Gdk.Key.c || keyval == Gdk.Key.C) {
                manager.switch_camera ();
                return true;
            }
            if (keyval == Gdk.Key.space || keyval == Gdk.Key.Return) {
                manager.capture_photo ();
                return true;
            }
            return false;
```

Add the two new signal handlers to the class:
```vala
        protected virtual void on_photo_captured (string path) {
            flash_revealer.set_reveal_child (true);
            Timeout.add (150, () => {
                flash_revealer.set_reveal_child (false);
                return false;
            });

            toast_overlay.add_toast (new Adw.Toast ("Saved %s".printf (Path.get_basename (path))));
        }

        protected virtual void on_photo_capture_failed (string message) {
            toast_overlay.add_toast (new Adw.Toast ("Couldn't save photo: %s".printf (message)));
        }
```

Add a small CSS style for the flash box. Create `data/cam.css`:
```css
.cam-flash {
    background-color: white;
    min-width: 100%;
    min-height: 100%;
}
```

Load it in `src/application.vala` — add this override to the `Application` class. For now this loads the CSS relative to the current working directory; Task 9 replaces this with a path derived from the install prefix:
```vala
        protected override void startup () {
            base.startup ();

            var provider = new Gtk.CssProvider ();
            provider.load_from_path (Path.build_filename (Environment.get_current_dir (), "data", "cam.css"));
            Gtk.StyleContext.add_provider_for_display (
                Gdk.Display.get_default (),
                provider,
                Gtk.STYLE_PROVIDER_PRIORITY_APPLICATION
            );
        }
```

- [ ] **Step 4: Build and manually verify capture**

Run:
```bash
meson compile -C build
cd build/src && ./cam
```
(Running from `build/src` so the relative `data/cam.css` path used above resolves — this is a development-only convenience; Task 9 fixes CSS loading to work from an installed location.)

Expected: click the shutter button — a brief white flash plays, a toast reading "Saved IMG_....jpg" appears, and the file exists:
```bash
ls -la ~/Pictures/IMG_*.jpg | tail -1
```
Open the newest file in an image viewer and confirm it matches what the preview showed at the moment of capture. Press `Space` and `Return` too, and confirm both also capture. Take three photos in a row and confirm all three are distinct, valid JPEG files (not empty/corrupt).

- [ ] **Step 5: Commit**

```bash
git add src/camera_manager.vala src/window.vala src/application.vala data/cam.css
git commit -m "Add photo capture with shutter flash and save-confirmation toast"
```

---

## Task 8: Pipeline error handling

**Files:**
- Modify: `src/window.vala` (already handles `pipeline_error` from Task 5 — this task verifies and, if needed, hardens it)

**Interfaces:**
- Consumes: `CameraManager.pipeline_error` signal (declared and connected in Task 5).

The `on_pipeline_error` handler and the "error" stack page were already built in Task 5. This task is verification: confirming the error path actually triggers and displays correctly when a camera can't be opened, since that couldn't be exercised until real hardware contention was possible to simulate.

- [ ] **Step 1: Manually trigger a device-busy error**

In a separate terminal, hold one of the camera devices open (use whichever device path Task 5 identified as "Camera 1", e.g. `/dev/video0`):
```bash
ffmpeg -f v4l2 -i /dev/video0 -f null -
```
Leave this running.

- [ ] **Step 2: Launch the app and confirm the error state**

Run:
```bash
cd build/src && ./cam
```
Expected: since `v4l2src` can't open the busy device, the window shows the "Camera Error" status page (not a crash, not a blank preview) with a description mentioning the device is busy or in use. Confirm the switch and shutter buttons don't crash the app if pressed in this state (they may no-op or show a "not ready" toast via the existing `photo_capture_failed` path — either is acceptable, just confirm no crash).

- [ ] **Step 3: Stop the interfering process and confirm recovery**

Stop the `ffmpeg` command (Ctrl-C in its terminal), then quit and relaunch `cam`.
Expected: the live preview now appears normally, confirming the error state was specific to that run and not a stuck/corrupted state.

- [ ] **Step 4: If the error state didn't appear as expected, fix `on_pipeline_error`/`build_pipeline`**

If `pipeline.set_state (Gst.State.PLAYING)` in `src/camera_manager.vala` returns `Gst.StateChangeReturn.ASYNC` and the error only arrives shortly after, note that `on_bus_message` is asynchronous — the error will still arrive as a bus message shortly after `build_pipeline()` returns, so `on_pipeline_error` should still fire within a second or two of launch. If it doesn't fire at all, add a print statement in `on_bus_message` to confirm what message types are arriving on the bus, and adjust the `if (message.type == Gst.MessageType.ERROR)` check accordingly based on what's actually observed.

- [ ] **Step 5: Commit (only if Step 4 required a code change)**

```bash
git add src/camera_manager.vala src/window.vala
git commit -m "Harden pipeline error reporting based on manual device-busy testing"
```

---

## Task 9: Desktop entry and install

**Files:**
- Create: `data/org.brucevanhorn.Cam.desktop`
- Modify: `data/meson.build`
- Modify: `src/application.vala` (fix CSS loading to work from an installed prefix)
- Modify: `src/meson.build` (pass the install prefix's data dir into the build so CSS loads correctly when installed)

**Interfaces:** None new — this task packages and installs everything built in Tasks 1–8.

- [ ] **Step 1: Write the desktop entry**

`data/org.brucevanhorn.Cam.desktop`:
```ini
[Desktop Entry]
Type=Application
Name=Camera
Comment=Take photos with your built-in cameras
Exec=cam
Icon=camera-photo-symbolic
Terminal=false
Categories=Graphics;Photography;
```

- [ ] **Step 2: Install the desktop entry and the CSS file via Meson**

Modify `data/meson.build`:
```meson
install_data('org.brucevanhorn.Cam.desktop',
  install_dir: join_paths(get_option('datadir'), 'applications'),
)

install_data('cam.css',
  install_dir: join_paths(get_option('datadir'), 'cam'),
)
```

- [ ] **Step 3: Make the app find its CSS file relative to the install prefix, not the working directory**

Modify `src/meson.build`: generate a small Vala constants file at configure time holding the installed data directory, and compile it into the executable. Replace the `executable('cam', ...)` call with:
```meson
config_vala = configure_file(
  input: 'config.vala.in',
  output: 'config.vala',
  configuration: {
    'DATADIR': join_paths(get_option('prefix'), get_option('datadir'), 'cam'),
  },
)

executable('cam', cam_sources + [config_vala],
  dependencies: [gtk_dep, adwaita_dep, gst_dep, gst_video_dep, glib_dep, gobject_dep],
  install: true,
)
```

Create `src/config.vala.in`:
```vala
namespace Cam.Config {
    public const string DATADIR = "@DATADIR@";
}
```

- [ ] **Step 4: Use the generated constant to load CSS correctly**

Modify `src/application.vala`'s `startup ()` override, replacing the `load_from_path` call from Task 7:
```vala
            provider.load_from_path (Path.build_filename (Cam.Config.DATADIR, "cam.css"));
```

- [ ] **Step 5: Build, install, and verify**

Run:
```bash
meson compile -C build
sudo meson install -C build
```
Expected: install succeeds, placing the `cam` binary under `/usr/local/bin`, `cam.css` under `/usr/local/share/cam/`, and the desktop entry under `/usr/local/share/applications/`.

Run:
```bash
which cam
cam
```
Expected: `cam` resolves on `PATH` (open a new terminal first if it doesn't — shells cache `PATH` lookups). The app launches, showing the live preview with the flash-styled CSS applied (confirm the flash still shows white on the next photo, proving the CSS loaded from the installed path, not the old working-directory-relative path).

Open GNOME's Activities overview and search "Camera" — expected: the app appears with the entry's icon and name, and launching it from there also works.

- [ ] **Step 6: Commit**

```bash
git add data/org.brucevanhorn.Cam.desktop data/meson.build src/meson.build src/config.vala.in src/application.vala
git commit -m "Package desktop entry and install cam with a prefix-relative data dir"
```
