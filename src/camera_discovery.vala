namespace Cam {
    public class CameraDiscovery : GLib.Object {
        public static string[] discover_capture_device_paths () {
            var monitor = new Gst.DeviceMonitor ();
            monitor.add_filter ("Video/Source", null);
            monitor.start ();

            var found = new GLib.List<string> ();
            foreach (Gst.Device device in monitor.get_devices ()) {
                Gst.Structure? props = device.get_properties ();
                if (props == null) {
                    continue;
                }

                // On plain V4L2 device-monitor backends the field is
                // "device.path". On PipeWire-backed systems (as used here)
                // V4L2 devices are wrapped by PipeWire and the path is
                // exposed as "api.v4l2.path" instead.
                string? path = null;
                if (props.has_field ("device.path")) {
                    path = props.get_string ("device.path");
                } else if (props.has_field ("api.v4l2.path")) {
                    path = props.get_string ("api.v4l2.path");
                }

                if (path != null) {
                    found.append (path);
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
