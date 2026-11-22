/*
 * Headerless Wayland native handle getters for GdkWayland-4.0.
 */
#include <moonbit.h>
#include <stdint.h>

void *linux_unwrap_gobject(void *wrapped);

void *gdk_wayland_display_get_wl_display(void *display);
void *gdk_wayland_display_get_egl_display(void *display);
void *gdk_wayland_display_get_wl_compositor(void *display);
void *gdk_wayland_surface_get_wl_surface(void *surface);

MOONBIT_FFI_EXPORT uint64_t mbt_gdk_wayland_display_get_wl_display(void *d_h) {
  void *d = linux_unwrap_gobject(d_h);
  return d != NULL ? (uint64_t)(uintptr_t)gdk_wayland_display_get_wl_display(d) : 0;
}

MOONBIT_FFI_EXPORT uint64_t mbt_gdk_wayland_display_get_egl_display(void *d_h) {
  void *d = linux_unwrap_gobject(d_h);
  return d != NULL ? (uint64_t)(uintptr_t)gdk_wayland_display_get_egl_display(d) : 0;
}

MOONBIT_FFI_EXPORT uint64_t mbt_gdk_wayland_display_get_wl_compositor(void *d_h) {
  void *d = linux_unwrap_gobject(d_h);
  return d != NULL ? (uint64_t)(uintptr_t)gdk_wayland_display_get_wl_compositor(d) : 0;
}

MOONBIT_FFI_EXPORT uint64_t mbt_gdk_wayland_surface_get_wl_surface(void *s_h) {
  void *s = linux_unwrap_gobject(s_h);
  return s != NULL ? (uint64_t)(uintptr_t)gdk_wayland_surface_get_wl_surface(s) : 0;
}
