namespace Cam {
    public class Window : Adw.ApplicationWindow {
        private CameraManager manager;
        private Gtk.Stack content_stack;
        private Gtk.Picture picture;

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

        private void build_ui () {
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

        private void on_preview_ready (Gdk.Paintable paintable) {
            picture.set_paintable (paintable);
            content_stack.set_visible_child_name ("preview");
        }

        private void on_pipeline_error (string message) {
            var error_page = (Adw.StatusPage) content_stack.get_child_by_name ("error");
            error_page.set_description (message);
            content_stack.set_visible_child_name ("error");
        }
    }
}
