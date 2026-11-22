///|
test "gdkx11: X11 GTypes resolve under Xvfb and Display casts cleanly" {
  let disp_gt = @GdkX11.X11Display::static_gtype()
  let surf_gt = @GdkX11.X11Surface::static_gtype()
  assert_true(disp_gt.raw() != 0UL)
  assert_true(surf_gt.raw() != 0UL)
  match @Gdk.Display::get_default() {
    Some(d) => {
      match @GdkX11.X11Display::cast(d) {
        Some(xd) => {
          assert_true(xd.xdisplay() != 0UL)
          assert_true(@GdkX11.display_get_xdisplay(xd) != 0UL)
          assert_true(xd.xscreen() != 0UL)
          assert_true(xd.xrootwindow() != 0UL)
        }
        None => ()
      }
    }
    None => ()
  }
}
