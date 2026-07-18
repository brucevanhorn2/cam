cam_sources = files(
  'main.vala',
  'application.vala',
  'window.vala',
  'photo_naming.vala',
  'camera_device.vala',
  'camera_labeler.vala',
  'camera_discovery.vala',
  'camera_manager.vala',
)

executable('cam', cam_sources,
  dependencies: [gtk_dep, adwaita_dep, gst_dep, gst_video_dep, glib_dep, gobject_dep],
  install: true,
)
