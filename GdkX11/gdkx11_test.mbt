///|
test "gdkx11: X11 GTypes resolve under Xvfb and Display casts cleanly" {
  let disp_gt = @GdkX11.X11Display::static_gtype()
  let surf_gt = @GdkX11.X11Surface::static_gtype()
  assert_true(disp_gt.raw() != 0UL)
  assert_true(surf_gt.raw() != 0UL)
  match @Gdk.Display::get_default() {
    Some(d) => {
      let _is_x11 : @GdkX11.X11Display? = @LinuxRuntime.cast(d)
    }
    None => ()
  }
}
