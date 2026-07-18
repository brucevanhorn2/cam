namespace Cam {
    public class CameraDevice : GLib.Object {
        public string path { get; construct; }
        public string label { get; construct; }

        public CameraDevice (string path, string label) {
            Object (path: path, label: label);
        }
    }
}
