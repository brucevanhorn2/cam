namespace Cam {
    public class CameraLabeler : GLib.Object {
        public static CameraDevice[] assign_labels (string[] paths, string[] names) {
            var devices = new CameraDevice[paths.length];
            for (int i = 0; i < paths.length; i++) {
                string name = names[i];
                string label = (name != null && name != "") ? name : "Camera %d".printf (i + 1);
                devices[i] = new CameraDevice (paths[i], label);
            }
            return devices;
        }
    }
}
