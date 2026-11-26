///|
/// - **Overlay**: c-procedural
///
/// Hand-written native X11 handle getters (`LNX-07`, never overwritten by `LinuxTools`).

///|
#borrow(d)
extern "C" fn c_x11_display_get_xdisplay(
  d : @LinuxRuntime.GObjectHandle,
) -> UInt64 = "mbt_gdk_x11_display_get_xdisplay"

///|
#borrow(d)
extern "C" fn c_x11_display_get_egl_display(
  d : @LinuxRuntime.GObjectHandle,
) -> UInt64 = "mbt_gdk_x11_display_get_egl_display"

///|
#borrow(d)
extern "C" fn c_x11_display_get_xscreen(
  d : @LinuxRuntime.GObjectHandle,
) -> UInt64 = "mbt_gdk_x11_display_get_xscreen"

///|
#borrow(d)
extern "C" fn c_x11_display_get_xrootwindow(
  d : @LinuxRuntime.GObjectHandle,
) -> UInt64 = "mbt_gdk_x11_display_get_xrootwindow"

///|
#borrow(s)
extern "C" fn c_x11_surface_get_xid(s : @LinuxRuntime.GObjectHandle) -> UInt64 = "mbt_gdk_x11_surface_get_xid"

///|
#borrow(sc)
extern "C" fn c_x11_screen_get_screen_number(
  sc : @LinuxRuntime.GObjectHandle,
) -> Int32 = "mbt_gdk_x11_screen_get_screen_number"

///|
/// Return the underlying Xlib `Display *` pointer as an opaque `UInt64`.
pub fn display_get_xdisplay(display : &IsX11Display) -> UInt64 {
  let h = display.as_gdkx11_x11_display().as_gobject()
  let r = c_x11_display_get_xdisplay(h)
  @LinuxRuntime.keep_alive_gobject(h)
  r
}

///|
/// Return the underlying Xlib `Screen *` pointer as an opaque `UInt64`.
pub fn display_get_screen(display : &IsX11Display) -> UInt64 {
  let h = display.as_gdkx11_x11_display().as_gobject()
  let r = c_x11_display_get_xscreen(h)
  @LinuxRuntime.keep_alive_gobject(h)
  r
}

///|
/// Return the underlying `Window` XID for `surface` as `UInt64`.
pub fn surface_get_xid(surface : &IsX11Surface) -> UInt64 {
  let h = surface.as_gdkx11_x11_surface().as_gobject()
  let r = c_x11_surface_get_xid(h)
  @LinuxRuntime.keep_alive_gobject(h)
  r
}

///|
pub fn X11Display::xdisplay(self : X11Display) -> UInt64 {
  display_get_xdisplay(self)
}

///|
pub fn X11Display::egl_display(self : X11Display) -> UInt64 {
  let h = self.as_gobject()
  let r = c_x11_display_get_egl_display(h)
  @LinuxRuntime.keep_alive_gobject(h)
  r
}

///|
pub fn X11Display::xscreen(self : X11Display) -> UInt64 {
  display_get_screen(self)
}

///|
pub fn X11Display::xrootwindow(self : X11Display) -> UInt64 {
  let h = self.as_gobject()
  let r = c_x11_display_get_xrootwindow(h)
  @LinuxRuntime.keep_alive_gobject(h)
  r
}

///|
pub fn X11Surface::xid(self : X11Surface) -> UInt64 {
  surface_get_xid(self)
}

///|
pub fn X11Screen::x11_screen_number(self : X11Screen) -> Int32 {
  let h = self.as_gobject()
  let r = c_x11_screen_get_screen_number(h)
  @LinuxRuntime.keep_alive_gobject(h)
  r
}
