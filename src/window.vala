namespace Cam {
    public class Window : Adw.ApplicationWindow {
        private CameraManager manager;
        private Gtk.Stack content_stack;
        private Gtk.Picture picture;
        private Gtk.MenuButton camera_menu_button;
        private Gtk.Popover camera_popover;
        private Gtk.Revealer flash_revealer;
        private Adw.ToastOverlay toast_overlay;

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
            manager.photo_captured.connect (on_photo_captured);
            manager.photo_capture_failed.connect (on_photo_capture_failed);

            build_ui ();

            if (!manager.has_cameras ()) {
                content_stack.set_visible_child_name ("empty");
            } else {
                content_stack.set_visible_child_name ("preview");
                manager.start ();
            }

            camera_menu_button.set_sensitive (manager.devices.length > 1);

            var key_controller = new Gtk.EventControllerKey ();
            key_controller.key_pressed.connect (on_key_pressed);
            // `Adw.ApplicationWindow` implements `Gtk.ShortcutManager`, which also
            // defines an `add_controller (Gtk.ShortcutController)` method; an
            // unqualified call resolves to that overload instead of
            // `Gtk.Widget.add_controller (Gtk.EventController)`. Cast to
            // `Gtk.Widget` explicitly to select the intended overload.
            ((Gtk.Widget) this).add_controller (key_controller);
        }

        private void build_ui () {
            var header = new Adw.HeaderBar ();
            var toolbar_view = new Adw.ToolbarView ();
            toolbar_view.add_top_bar (header);

            camera_popover = new Gtk.Popover ();
            camera_popover.show.connect (populate_camera_popover);

            camera_menu_button = new Gtk.MenuButton ();
            camera_menu_button.set_icon_name ("camera-switch-symbolic");
            camera_menu_button.set_tooltip_text ("Choose camera");
            camera_menu_button.add_css_class ("circular");
            camera_menu_button.set_popover (camera_popover);
            header.pack_end (camera_menu_button);

            content_stack = new Gtk.Stack ();

            picture = new Gtk.Picture ();
            picture.set_content_fit (Gtk.ContentFit.COVER);

            var overlay = new Gtk.Overlay ();
            overlay.set_child (picture);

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
            // GTK4 CSS rejects percentage values for min-width/min-height (see
            // data/cam.css), so the flash box would otherwise collapse to its
            // default zero natural size and never actually cover the preview.
            // hexpand/vexpand is GTK4's real mechanism for "fill the overlay":
            // Gtk.Overlay allocates an overlay child its own full size when the
            // child requests expansion.
            flash.set_hexpand (true);
            flash.set_vexpand (true);
            flash_revealer = new Gtk.Revealer ();
            flash_revealer.set_child (flash);
            flash_revealer.set_transition_type (Gtk.RevealerTransitionType.CROSSFADE);
            flash_revealer.set_transition_duration (150);
            flash_revealer.set_reveal_child (false);
            overlay.add_overlay (flash_revealer);

            content_stack.add_named (overlay, "preview");

            var empty_state = new Adw.StatusPage ();
            empty_state.set_icon_name ("camera-disabled-symbolic");
            empty_state.set_title ("No Camera Found");
            empty_state.set_description ("Connect a camera to start taking photos.");
            content_stack.add_named (empty_state, "empty");

            var error_state = new Adw.StatusPage ();
            error_state.set_icon_name ("dialog-error-symbolic");
            error_state.set_title ("Camera Error");
            content_stack.add_named (error_state, "error");

            toolbar_view.set_content (content_stack);

            toast_overlay = new Adw.ToastOverlay ();
            toast_overlay.set_child (toolbar_view);
            set_content (toast_overlay);
        }

        private void populate_camera_popover () {
            var list = new Gtk.Box (Gtk.Orientation.VERTICAL, 0);

            for (int i = 0; i < manager.devices.length; i++) {
                var device = manager.devices[i];

                var row = new Gtk.Button ();
                row.add_css_class ("flat");

                var row_box = new Gtk.Box (Gtk.Orientation.HORIZONTAL, 8);
                var check = new Gtk.Image ();
                check.set_pixel_size (16);
                if (i == manager.current_index) {
                    check.set_from_icon_name ("object-select-symbolic");
                }
                row_box.append (check);
                row_box.append (new Gtk.Label (device.label));
                row.set_child (row_box);

                int index = i;
                row.clicked.connect (() => {
                    manager.select_camera (index);
                    camera_popover.popdown ();
                });

                list.append (row);
            }

            camera_popover.set_child (list);
        }

        private void on_preview_ready (Gdk.Paintable paintable) {
            picture.set_paintable (paintable);
            content_stack.set_visible_child_name ("preview");
        }

        private void on_pipeline_error (string message) {
            var error_page = (Adw.StatusPage) content_stack.get_child_by_name ("error");
            error_page.set_description (message);
            content_stack.set_visible_child_name ("error");
        }

        private bool on_key_pressed (Gtk.EventControllerKey controller, uint keyval, uint keycode, Gdk.ModifierType state) {
            if (keyval == Gdk.Key.c || keyval == Gdk.Key.C) {
                manager.switch_camera ();
                return true;
            }
            if (keyval == Gdk.Key.space || keyval == Gdk.Key.Return) {
                manager.capture_photo ();
                return true;
            }
            return false;
        }

        private void on_photo_captured (string path) {
            flash_revealer.set_reveal_child (true);
            Timeout.add (150, () => {
                flash_revealer.set_reveal_child (false);
                return false;
            });

            toast_overlay.add_toast (new Adw.Toast ("Saved %s".printf (Path.get_basename (path))));
        }

        private void on_photo_capture_failed (string message) {
            toast_overlay.add_toast (new Adw.Toast ("Couldn't save photo: %s".printf (message)));
        }
    }
}
