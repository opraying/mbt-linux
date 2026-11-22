/*
 * Headerless X11 native handle getters for GdkX11-4.0.
 */
#include <moonbit.h>
#include <stdint.h>

void *linux_unwrap_gobject(void *wrapped);

void *gdk_x11_display_get_xdisplay(void *display);
void *gdk_x11_display_get_egl_display(void *display);
void *gdk_x11_display_get_xscreen(void *display);
unsigned long gdk_x11_display_get_xrootwindow(void *display);
unsigned long gdk_x11_surface_get_xid(void *surface);
int32_t gdk_x11_screen_get_screen_number(void *screen);

MOONBIT_FFI_EXPORT uint64_t mbt_gdk_x11_display_get_xdisplay(void *d_h) {
  void *d = linux_unwrap_gobject(d_h);
  return d != NULL ? (uint64_t)(uintptr_t)gdk_x11_display_get_xdisplay(d) : 0;
}

MOONBIT_FFI_EXPORT uint64_t mbt_gdk_x11_display_get_egl_display(void *d_h) {
  void *d = linux_unwrap_gobject(d_h);
  return d != NULL ? (uint64_t)(uintptr_t)gdk_x11_display_get_egl_display(d) : 0;
}

MOONBIT_FFI_EXPORT uint64_t mbt_gdk_x11_display_get_xscreen(void *d_h) {
  void *d = linux_unwrap_gobject(d_h);
  return d != NULL ? (uint64_t)(uintptr_t)gdk_x11_display_get_xscreen(d) : 0;
}

MOONBIT_FFI_EXPORT uint64_t mbt_gdk_x11_display_get_xrootwindow(void *d_h) {
  void *d = linux_unwrap_gobject(d_h);
  return d != NULL ? (uint64_t)gdk_x11_display_get_xrootwindow(d) : 0;
}

MOONBIT_FFI_EXPORT uint64_t mbt_gdk_x11_surface_get_xid(void *s_h) {
  void *s = linux_unwrap_gobject(s_h);
  return s != NULL ? (uint64_t)gdk_x11_surface_get_xid(s) : 0;
}

MOONBIT_FFI_EXPORT int32_t mbt_gdk_x11_screen_get_screen_number(void *sc_h) {
  void *sc = linux_unwrap_gobject(sc_h);
  return sc != NULL ? gdk_x11_screen_get_screen_number(sc) : -1;
}
