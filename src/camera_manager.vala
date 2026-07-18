namespace Cam {
    public class CameraManager : GLib.Object {
        public signal void preview_ready (Gdk.Paintable paintable);
        public signal void pipeline_error (string message);
        public signal void photo_captured (string path);
        public signal void photo_capture_failed (string message);

        public CameraDevice[] devices { get; private set; }
        public int current_index { get; private set; default = 0; }

        private Gst.Pipeline? pipeline = null;
        private Gst.Element? capture_valve = null;
        private Gst.Element? capture_sink = null;
        private uint bus_watch_id = 0;

        public CameraManager () {
            devices = CameraLabeler.assign_labels (CameraDiscovery.discover_capture_device_paths ());
        }

        public bool has_cameras () {
            return devices.length > 0;
        }

        public void start () {
            if (!has_cameras ()) {
                return;
            }
            build_pipeline (devices[current_index].path);
        }

        public void switch_camera () {
            if (devices.length < 2) {
                return;
            }
            teardown_pipeline ();
            current_index = (current_index + 1) % devices.length;
            build_pipeline (devices[current_index].path);
        }

        private void build_pipeline (string device_path) {
            var src = Gst.ElementFactory.make ("v4l2src", "src");
            var convert = Gst.ElementFactory.make ("videoconvert", "convert");
            var tee = Gst.ElementFactory.make ("tee", "tee");

            var preview_queue = Gst.ElementFactory.make ("queue", "preview-queue");
            var preview_sink = Gst.ElementFactory.make ("gtk4paintablesink", "preview-sink");

            var capture_queue = Gst.ElementFactory.make ("queue", "capture-queue");
            var valve = Gst.ElementFactory.make ("valve", "capture-valve");
            var jpeg = Gst.ElementFactory.make ("jpegenc", "jpeg");
            var sink = Gst.ElementFactory.make ("filesink", "capture-sink");

            if (src == null || convert == null || tee == null ||
                preview_queue == null || preview_sink == null ||
                capture_queue == null || valve == null || jpeg == null || sink == null) {
                pipeline_error ("Failed to create GStreamer elements");
                return;
            }

            src.set_property ("device", device_path);
            valve.set_property ("drop", true);
            sink.set_property ("location", "/dev/null");
            // The valve drops every buffer while capture is dormant, so the
            // capture-branch sink never receives a first buffer. A sink with
            // the default async=true can only report preroll complete once
            // it has rendered a buffer, so it would otherwise never finish
            // prerolling and the whole pipeline (including the preview
            // branch) would stall waiting for it. async=false lets this sink
            // preroll immediately without data so the live preview is not
            // blocked by the dormant capture branch.
            sink.set_property ("async", false);

            pipeline = new Gst.Pipeline ("cam-pipeline");
            pipeline.add_many (src, convert, tee, preview_queue, preview_sink,
                capture_queue, valve, jpeg, sink);

            if (!src.link (convert) || !convert.link (tee)) {
                teardown_pipeline ();
                pipeline_error ("Failed to link camera source");
                return;
            }
            if (!tee.link (preview_queue) || !preview_queue.link (preview_sink)) {
                teardown_pipeline ();
                pipeline_error ("Failed to link preview branch");
                return;
            }
            if (!tee.link (capture_queue) || !capture_queue.link (valve) ||
                !valve.link (jpeg) || !jpeg.link (sink)) {
                teardown_pipeline ();
                pipeline_error ("Failed to link capture branch");
                return;
            }

            capture_valve = valve;
            capture_sink = sink;

            var bus = pipeline.get_bus ();
            bus_watch_id = bus.add_watch (GLib.Priority.DEFAULT, on_bus_message);

            pipeline.set_state (Gst.State.PLAYING);

            Value paintable_value = Value (typeof (Gdk.Paintable));
            preview_sink.get_property ("paintable", ref paintable_value);
            var paintable = (Gdk.Paintable) paintable_value.get_object ();
            if (paintable != null) {
                preview_ready (paintable);
            }
        }

        private bool on_bus_message (Gst.Bus bus, Gst.Message message) {
            if (message.type == Gst.MessageType.ERROR) {
                GLib.Error err;
                string debug_info;
                message.parse_error (out err, out debug_info);
                pipeline_error (err.message);
            }
            return true;
        }

        private void teardown_pipeline () {
            if (pipeline == null) {
                return;
            }
            if (bus_watch_id != 0) {
                Source.remove (bus_watch_id);
                bus_watch_id = 0;
            }
            pipeline.set_state (Gst.State.NULL);
            pipeline = null;
            capture_valve = null;
            capture_sink = null;
        }
    }
}
