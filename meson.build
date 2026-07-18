project('cam', 'vala', 'c',
  version: '0.1.0',
  default_options: ['warning_level=2', 'c_std=gnu11'],
)

gtk_dep = dependency('gtk4')
adwaita_dep = dependency('libadwaita-1')
gst_dep = dependency('gstreamer-1.0')
gst_video_dep = dependency('gstreamer-video-1.0')
glib_dep = dependency('glib-2.0')
gobject_dep = dependency('gobject-2.0')

subdir('src')
subdir('data')
subdir('tests')
