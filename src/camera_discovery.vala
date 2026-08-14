namespace Cam {
    public class CameraDiscovery : GLib.Object {
        public static string[] discover_capture_device_paths (out string[] names) {
            var monitor = new Gst.DeviceMonitor ();
            monitor.add_filter ("Video/Source", null);
            monitor.start ();

            var found_paths = new GLib.List<string> ();
            var found_names = new GLib.List<string> ();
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
                    found_paths.append (path);
                    found_names.append (device.get_display_name () ?? "");
                }
            }

            monitor.stop ();

            var paths = new string[found_paths.length ()];
            int i = 0;
            foreach (string path in found_paths) {
                paths[i] = path;
                i++;
            }

            names = new string[found_names.length ()];
            i = 0;
            foreach (string name in found_names) {
                names[i] = name;
                i++;
            }

            return paths;
        }
    }
}
