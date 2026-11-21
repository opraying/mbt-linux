/*
 * Headerless Cairo 2D drawing shims bridging Cairo.Context (BoxedHandle) to
 * libcairo.so.2 without depending on C development headers.
 */
#include <moonbit.h>

void *linux_unwrap_boxed(void *wrapped);

void cairo_save(void *cr);
void cairo_restore(void *cr);
void cairo_set_source_rgb(void *cr, double red, double green, double blue);
void cairo_set_source_rgba(void *cr, double red, double green, double blue,
                           double alpha);
void cairo_set_line_width(void *cr, double width);
void cairo_move_to(void *cr, double x, double y);
void cairo_line_to(void *cr, double x, double y);
void cairo_rectangle(void *cr, double x, double y, double width, double height);
void cairo_arc(void *cr, double xc, double yc, double radius, double angle1,
               double angle2);
void cairo_new_path(void *cr);
void cairo_new_sub_path(void *cr);
void cairo_close_path(void *cr);
void cairo_fill(void *cr);
void cairo_fill_preserve(void *cr);
void cairo_stroke(void *cr);
void cairo_stroke_preserve(void *cr);
void cairo_paint(void *cr);

MOONBIT_FFI_EXPORT void mbt_cairo_draw_save(void *cr_h) {
  void *cr = linux_unwrap_boxed(cr_h);
  if (cr != NULL) { cairo_save(cr); }
}

MOONBIT_FFI_EXPORT void mbt_cairo_draw_restore(void *cr_h) {
  void *cr = linux_unwrap_boxed(cr_h);
  if (cr != NULL) { cairo_restore(cr); }
}

MOONBIT_FFI_EXPORT void mbt_cairo_draw_set_source_rgb(void *cr_h, double r,
                                                      double g, double b) {
  void *cr = linux_unwrap_boxed(cr_h);
  if (cr != NULL) { cairo_set_source_rgb(cr, r, g, b); }
}

MOONBIT_FFI_EXPORT void mbt_cairo_draw_set_source_rgba(void *cr_h, double r,
                                                       double g, double b,
                                                       double a) {
  void *cr = linux_unwrap_boxed(cr_h);
  if (cr != NULL) { cairo_set_source_rgba(cr, r, g, b, a); }
}

MOONBIT_FFI_EXPORT void mbt_cairo_draw_set_line_width(void *cr_h, double w) {
  void *cr = linux_unwrap_boxed(cr_h);
  if (cr != NULL) { cairo_set_line_width(cr, w); }
}

MOONBIT_FFI_EXPORT void mbt_cairo_draw_move_to(void *cr_h, double x, double y) {
  void *cr = linux_unwrap_boxed(cr_h);
  if (cr != NULL) { cairo_move_to(cr, x, y); }
}

MOONBIT_FFI_EXPORT void mbt_cairo_draw_line_to(void *cr_h, double x, double y) {
  void *cr = linux_unwrap_boxed(cr_h);
  if (cr != NULL) { cairo_line_to(cr, x, y); }
}

MOONBIT_FFI_EXPORT void mbt_cairo_draw_rectangle(void *cr_h, double x, double y,
                                                   double w, double h) {
  void *cr = linux_unwrap_boxed(cr_h);
  if (cr != NULL) { cairo_rectangle(cr, x, y, w, h); }
}

MOONBIT_FFI_EXPORT void mbt_cairo_draw_arc(void *cr_h, double xc, double yc,
                                             double radius, double angle1,
                                             double angle2) {
  void *cr = linux_unwrap_boxed(cr_h);
  if (cr != NULL) { cairo_arc(cr, xc, yc, radius, angle1, angle2); }
}

MOONBIT_FFI_EXPORT void mbt_cairo_draw_new_path(void *cr_h) {
  void *cr = linux_unwrap_boxed(cr_h);
  if (cr != NULL) { cairo_new_path(cr); }
}

MOONBIT_FFI_EXPORT void mbt_cairo_draw_new_sub_path(void *cr_h) {
  void *cr = linux_unwrap_boxed(cr_h);
  if (cr != NULL) { cairo_new_sub_path(cr); }
}

MOONBIT_FFI_EXPORT void mbt_cairo_draw_close_path(void *cr_h) {
  void *cr = linux_unwrap_boxed(cr_h);
  if (cr != NULL) { cairo_close_path(cr); }
}

MOONBIT_FFI_EXPORT void mbt_cairo_draw_fill(void *cr_h) {
  void *cr = linux_unwrap_boxed(cr_h);
  if (cr != NULL) { cairo_fill(cr); }
}

MOONBIT_FFI_EXPORT void mbt_cairo_draw_fill_preserve(void *cr_h) {
  void *cr = linux_unwrap_boxed(cr_h);
  if (cr != NULL) { cairo_fill_preserve(cr); }
}

MOONBIT_FFI_EXPORT void mbt_cairo_draw_stroke(void *cr_h) {
  void *cr = linux_unwrap_boxed(cr_h);
  if (cr != NULL) { cairo_stroke(cr); }
}

MOONBIT_FFI_EXPORT void mbt_cairo_draw_stroke_preserve(void *cr_h) {
  void *cr = linux_unwrap_boxed(cr_h);
  if (cr != NULL) { cairo_stroke_preserve(cr); }
}

MOONBIT_FFI_EXPORT void mbt_cairo_draw_paint(void *cr_h) {
  void *cr = linux_unwrap_boxed(cr_h);
  if (cr != NULL) { cairo_paint(cr); }
}
