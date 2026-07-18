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
