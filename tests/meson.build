test_photo_naming = executable('test-photo-naming',
  ['test_photo_naming.vala', join_paths(meson.project_source_root(), 'src', 'photo_naming.vala')],
  dependencies: [glib_dep, gobject_dep],
  install: false,
)
test('photo-naming', test_photo_naming)

test_camera_labeler = executable('test-camera-labeler',
  ['test_camera_labeler.vala', join_paths(meson.project_source_root(), 'src', 'camera_labeler.vala'), join_paths(meson.project_source_root(), 'src', 'camera_device.vala')],
  dependencies: [glib_dep, gobject_dep],
  install: false,
)
test('camera-labeler', test_camera_labeler)
