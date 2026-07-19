int main (string[] args) {
    Gst.init (ref args);
    var app = new Cam.Application ();
    return app.run (args);
}
