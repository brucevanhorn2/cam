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

config_vala = configure_file(
  input: 'config.vala.in',
  output: 'config.vala',
  configuration: {
    'DATADIR': join_paths(get_option('prefix'), get_option('datadir'), 'cam'),
  },
)

executable('cam', cam_sources + [config_vala],
  dependencies: [gtk_dep, adwaita_dep, gst_dep, gst_video_dep, glib_dep, gobject_dep],
  install: true,
)
