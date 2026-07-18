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
