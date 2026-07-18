cam_sources = files(
  'main.vala',
  'application.vala',
  'window.vala',
)

executable('cam', cam_sources,
  dependencies: [gtk_dep, adwaita_dep, gst_dep, gst_video_dep, glib_dep, gobject_dep],
  install: true,
)
