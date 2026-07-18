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
