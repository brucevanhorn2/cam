void test_generate_filename_basic () {
    var tz = new TimeZone.local ();
    var dt = new DateTime (tz, 2026, 7, 17, 14, 5, 9.0);
    string result = Cam.PhotoNaming.generate_filename (dt);
    assert (result == "IMG_20260717_140509.jpg");
}

void test_generate_filename_pads_single_digits () {
    var tz = new TimeZone.local ();
    var dt = new DateTime (tz, 2026, 1, 2, 3, 4, 5.0);
    string result = Cam.PhotoNaming.generate_filename (dt);
    assert (result == "IMG_20260102_030405.jpg");
}

int main (string[] args) {
    Test.init (ref args);
    Test.add_func ("/photo-naming/basic", test_generate_filename_basic);
    Test.add_func ("/photo-naming/pads-single-digits", test_generate_filename_pads_single_digits);
    return Test.run ();
}
