///|
/// - **Overlay**: c-procedural
///
/// Hand-written native Wayland handle getters (`LNX-07`, never overwritten by `LinuxTools`).

///|
#borrow(d)
extern "C" fn c_wl_display_get_wl_display(
  d : @LinuxRuntime.GObjectHandle,
) -> UInt64 = "mbt_gdk_wayland_display_get_wl_display"

///|
#borrow(d)
extern "C" fn c_wl_display_get_egl_display(
  d : @LinuxRuntime.GObjectHandle,
) -> UInt64 = "mbt_gdk_wayland_display_get_egl_display"

///|
#borrow(d)
extern "C" fn c_wl_display_get_wl_compositor(
  d : @LinuxRuntime.GObjectHandle,
) -> UInt64 = "mbt_gdk_wayland_display_get_wl_compositor"

///|
#borrow(s)
extern "C" fn c_wl_surface_get_wl_surface(
  s : @LinuxRuntime.GObjectHandle,
) -> UInt64 = "mbt_gdk_wayland_surface_get_wl_surface"

///|
/// Return the underlying `struct wl_display *` pointer as an opaque `UInt64`.
pub fn display_get_wl_display(display : &IsWaylandDisplay) -> UInt64 {
  let h = display.as_gdkwayland_wayland_display().as_gobject()
  let r = c_wl_display_get_wl_display(h)
  @LinuxRuntime.keep_alive_gobject(h)
  r
}

///|
/// Return the underlying `EGLDisplay` handle as an opaque `UInt64`.
pub fn display_get_egl_display(display : &IsWaylandDisplay) -> UInt64 {
  let h = display.as_gdkwayland_wayland_display().as_gobject()
  let r = c_wl_display_get_egl_display(h)
  @LinuxRuntime.keep_alive_gobject(h)
  r
}

///|
/// Return the underlying `struct wl_compositor *` pointer as an opaque `UInt64`.
pub fn WaylandDisplay::wl_compositor(self : WaylandDisplay) -> UInt64 {
  let h = self.as_gobject()
  let r = c_wl_display_get_wl_compositor(h)
  @LinuxRuntime.keep_alive_gobject(h)
  r
}

///|
/// Return the underlying `struct wl_surface *` pointer as an opaque `UInt64`.
pub fn surface_get_wl_surface(surface : &IsWaylandSurface) -> UInt64 {
  let h = surface.as_gdkwayland_wayland_surface().as_gobject()
  let r = c_wl_surface_get_wl_surface(h)
  @LinuxRuntime.keep_alive_gobject(h)
  r
}

///|
pub fn WaylandDisplay::wl_display(self : WaylandDisplay) -> UInt64 {
  display_get_wl_display(self)
}

///|
pub fn WaylandDisplay::egl_display(self : WaylandDisplay) -> UInt64 {
  display_get_egl_display(self)
}

///|
pub fn WaylandSurface::wl_surface(self : WaylandSurface) -> UInt64 {
  surface_get_wl_surface(self)
}
