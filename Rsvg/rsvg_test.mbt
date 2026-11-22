///|
test "rsvg: parse inline SVG, intrinsic size, render to Pixbuf, 0 leaks" {
  let before_obj = @LinuxRuntime.live_gobjects()
  let before_cls = @LinuxRuntime.live_closures()

  fn scope() -> Unit raise {
    let svg =
      #|<svg xmlns="http://www.w3.org/2000/svg" width="64" height="48" viewBox="0 0 64 48">
      #|  <rect x="4" y="4" width="56" height="40" rx="8" fill="#3584e4"/>
      #|  <circle cx="32" cy="24" r="10" fill="#ffffff"/>
      #|</svg>
    let handle = @Rsvg.Handle::new_from_data(@LinuxRuntime.utf8_bytes(svg))
    match handle.get_intrinsic_size_in_pixels() {
      Some((w, h)) => {
        assert_eq(w.to_int(), 64)
        assert_eq(h.to_int(), 48)
      }
      None => abort("expected intrinsic pixel dimensions from SVG")
    }
    let pb = handle.get_pixbuf().unwrap()
    assert_eq(pb.get_width(), 64)
    assert_eq(pb.get_height(), 48)
    assert_true(pb.get_has_alpha())
  }

  scope()
  assert_eq(@LinuxRuntime.live_gobjects(), before_obj)
  assert_eq(@LinuxRuntime.live_closures(), before_cls)
}
