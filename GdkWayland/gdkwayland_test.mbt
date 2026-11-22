///|
test "gdkwayland: Wayland GTypes resolve and cast checks work" {
  let disp_gt = @GdkWayland.WaylandDisplay::static_gtype()
  let surf_gt = @GdkWayland.WaylandSurface::static_gtype()
  assert_true(disp_gt.raw() != 0UL)
  assert_true(surf_gt.raw() != 0UL)
  match @Gdk.Display::get_default() {
    Some(d) => {
      match @GdkWayland.WaylandDisplay::cast(d) {
        Some(wl) => {
          assert_true(wl.wl_display() != 0UL)
          assert_true(@GdkWayland.display_get_wl_display(wl) != 0UL)
        }
        None => ()
      }
    }
    None => ()
  }
}
