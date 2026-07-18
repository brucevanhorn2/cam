test_photo_naming = executable('test-photo-naming',
  ['test_photo_naming.vala', join_paths(meson.source_root(), 'src', 'photo_naming.vala')],
  dependencies: [glib_dep, gobject_dep],
  install: false,
)
test('photo-naming', test_photo_naming)
