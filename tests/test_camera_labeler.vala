void test_assign_labels_uses_device_names () {
    string[] paths = { "/dev/video2", "/dev/video0" };
    string[] names = { "Document Camera (V4L2)", "FN80AF-443H (V4L2)" };
    Cam.CameraDevice[] devices = Cam.CameraLabeler.assign_labels (paths, names);

    assert (devices.length == 2);
    assert (devices[0].path == "/dev/video2");
    assert (devices[0].label == "Document Camera (V4L2)");
    assert (devices[1].path == "/dev/video0");
    assert (devices[1].label == "FN80AF-443H (V4L2)");
}

void test_assign_labels_falls_back_when_name_missing () {
    string[] paths = { "/dev/video2", "/dev/video0" };
    string[] names = { "", "Full HD Camera (V4L2)" };
    Cam.CameraDevice[] devices = Cam.CameraLabeler.assign_labels (paths, names);

    assert (devices.length == 2);
    assert (devices[0].label == "Camera 1");
    assert (devices[1].label == "Full HD Camera (V4L2)");
}

void test_assign_labels_empty_input () {
    string[] paths = {};
    string[] names = {};
    Cam.CameraDevice[] devices = Cam.CameraLabeler.assign_labels (paths, names);
    assert (devices.length == 0);
}

int main (string[] args) {
    Test.init (ref args);
    Test.add_func ("/camera-labeler/uses-device-names", test_assign_labels_uses_device_names);
    Test.add_func ("/camera-labeler/falls-back-when-name-missing", test_assign_labels_falls_back_when_name_missing);
    Test.add_func ("/camera-labeler/empty-input", test_assign_labels_empty_input);
    return Test.run ();
}
