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
