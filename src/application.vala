namespace Cam {
    public class Application : Adw.Application {
        public Application () {
            Object (
                application_id: "org.brucevanhorn.Cam",
                flags: ApplicationFlags.FLAGS_NONE
            );
        }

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

        protected override void activate () {
            var window = new Cam.Window (this);
            window.present ();
        }
    }
}
