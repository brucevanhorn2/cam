void test_assign_labels_orders_sequentially () {
    string[] paths = { "/dev/video0", "/dev/video2" };
    Cam.CameraDevice[] devices = Cam.CameraLabeler.assign_labels (paths);

    assert (devices.length == 2);
    assert (devices[0].path == "/dev/video0");
    assert (devices[0].label == "Camera 1");
    assert (devices[1].path == "/dev/video2");
    assert (devices[1].label == "Camera 2");
}

void test_assign_labels_empty_input () {
    string[] paths = {};
    Cam.CameraDevice[] devices = Cam.CameraLabeler.assign_labels (paths);
    assert (devices.length == 0);
}

int main (string[] args) {
    Test.init (ref args);
    Test.add_func ("/camera-labeler/orders-sequentially", test_assign_labels_orders_sequentially);
    Test.add_func ("/camera-labeler/empty-input", test_assign_labels_empty_input);
    return Test.run ();
}
