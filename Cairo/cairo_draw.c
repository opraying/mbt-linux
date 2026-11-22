/*
 * Headerless Cairo 2D drawing shims bridging Cairo.Context (BoxedHandle) to
 * libcairo.so.2 without depending on C development headers.
 */
#include <moonbit.h>

#include <stddef.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>

int32_t linux_gil_release(void);
void linux_gil_restore_ptr(int32_t *token);
#define LINUX_GIL_RELEASE_SCOPE                                                \
  int32_t linux_gil_tok_ __attribute__((cleanup(linux_gil_restore_ptr),        \
                                        unused)) = linux_gil_release()

void *linux_unwrap_boxed(void *wrapped);
void *linux_wrap_boxed(void *ptr, size_t gtype, void *copy_fn, void *free_fn,
                       int32_t transfer_full);
void *linux_null_boxed(void);
char *linux_string_to_utf8(moonbit_string_t s);
moonbit_bytes_t linux_null_bytes(void);
const void *linux_bytes_ptr(moonbit_bytes_t b);
size_t linux_bytes_len(moonbit_bytes_t b);

size_t cairo_gobject_context_get_type(void);
size_t cairo_gobject_surface_get_type(void);
size_t cairo_gobject_pattern_get_type(void);

void *cairo_image_surface_create(int32_t format, int32_t width, int32_t height);
void *cairo_image_surface_create_for_data(unsigned char *data, int32_t format,
                                          int32_t width, int32_t height,
                                          int32_t stride);
int32_t cairo_format_stride_for_width(int32_t format, int32_t width);
int32_t cairo_surface_set_user_data(void *surface, const void *key,
                                    void *user_data, void (*destroy)(void *));
void cairo_surface_destroy(void *surface);
int32_t cairo_surface_status(void *surface);
void cairo_surface_flush(void *surface);
void cairo_surface_mark_dirty(void *surface);
int32_t cairo_image_surface_get_width(void *surface);
int32_t cairo_image_surface_get_height(void *surface);
int32_t cairo_image_surface_get_stride(void *surface);
unsigned char *cairo_image_surface_get_data(void *surface);
int32_t cairo_surface_write_to_png(void *surface, const char *filename);

void *cairo_create(void *target);
void cairo_save(void *cr);
void cairo_restore(void *cr);
void cairo_set_source_rgb(void *cr, double red, double green, double blue);
void cairo_set_source_rgba(void *cr, double red, double green, double blue,
                           double alpha);
void cairo_set_source(void *cr, void *source);
void cairo_set_source_surface(void *cr, void *surface, double x, double y);
void cairo_set_operator(void *cr, int32_t op);
void cairo_set_line_width(void *cr, double width);
void cairo_set_line_cap(void *cr, int32_t line_cap);
void cairo_set_line_join(void *cr, int32_t line_join);
void cairo_set_fill_rule(void *cr, int32_t fill_rule);
void cairo_set_dash(void *cr, const double *dashes, int32_t num_dashes,
                    double offset);
void cairo_move_to(void *cr, double x, double y);
void cairo_line_to(void *cr, double x, double y);
void cairo_curve_to(void *cr, double x1, double y1, double x2, double y2,
                    double x3, double y3);
void cairo_rel_curve_to(void *cr, double dx1, double dy1, double dx2, double dy2,
                        double dx3, double dy3);
void cairo_rectangle(void *cr, double x, double y, double width, double height);
void cairo_arc(void *cr, double xc, double yc, double radius, double angle1,
               double angle2);
void cairo_arc_negative(void *cr, double xc, double yc, double radius,
                        double angle1, double angle2);
void cairo_new_path(void *cr);
void cairo_new_sub_path(void *cr);
void cairo_close_path(void *cr);
void cairo_fill(void *cr);
void cairo_fill_preserve(void *cr);
void cairo_stroke(void *cr);
void cairo_stroke_preserve(void *cr);
void cairo_clip(void *cr);
void cairo_clip_preserve(void *cr);
void cairo_reset_clip(void *cr);
void cairo_paint(void *cr);
void cairo_paint_with_alpha(void *cr, double alpha);
void cairo_mask_surface(void *cr, void *surface, double surface_x,
                        double surface_y);
void cairo_push_group(void *cr);
void cairo_pop_group_to_source(void *cr);
void cairo_translate(void *cr, double tx, double ty);
void cairo_scale(void *cr, double sx, double sy);
void cairo_rotate(void *cr, double angle);
void cairo_identity_matrix(void *cr);

typedef struct {
  double xx;
  double yx;
  double xy;
  double yy;
  double x0;
  double y0;
} mbt_cairo_matrix_t;

void cairo_matrix_init_rotate(mbt_cairo_matrix_t *matrix, double radians);
void cairo_transform(void *cr, const mbt_cairo_matrix_t *matrix);
void cairo_set_matrix(void *cr, const mbt_cairo_matrix_t *matrix);
void cairo_get_matrix(void *cr, mbt_cairo_matrix_t *matrix);

void *cairo_pattern_create_linear(double x0, double y0, double x1, double y1);
void *cairo_pattern_create_radial(double cx0, double cy0, double radius0,
                                  double cx1, double cy1, double radius1);
void cairo_pattern_add_color_stop_rgb(void *pattern, double offset, double red,
                                      double green, double blue);
void cairo_pattern_add_color_stop_rgba(void *pattern, double offset, double red,
                                       double green, double blue, double alpha);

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

MOONBIT_FFI_EXPORT void *mbt_cairo_image_surface_create(int32_t fmt, int32_t w,
                                                        int32_t h) {
  void *s = cairo_image_surface_create(fmt, w, h);
  if (s == NULL) { return linux_null_boxed(); }
  return linux_wrap_boxed(s, cairo_gobject_surface_get_type(), NULL, NULL, 1);
}

static const int mbt_cairo_data_key = 0;

MOONBIT_FFI_EXPORT void *mbt_cairo_image_surface_create_for_data(
    moonbit_bytes_t data, int32_t fmt, int32_t w, int32_t h, int32_t has_stride,
    int32_t stride) {
  if (data == NULL || w <= 0 || h <= 0) {
    return linux_null_boxed();
  }
  int32_t min_stride = cairo_format_stride_for_width(fmt, w);
  if (min_stride <= 0) {
    return linux_null_boxed();
  }
  int32_t eff_stride = has_stride ? stride : min_stride;
  if (eff_stride < min_stride || (size_t)eff_stride > SIZE_MAX / (size_t)h) {
    return linux_null_boxed();
  }
  size_t required = (size_t)eff_stride * (size_t)h;
  const void *src = linux_bytes_ptr(data);
  size_t src_len = linux_bytes_len(data);
  if (src == NULL || src_len < required) {
    return linux_null_boxed();
  }
  unsigned char *buf = (unsigned char *)malloc(required);
  if (buf == NULL) {
    return linux_null_boxed();
  }
  memcpy(buf, src, required);
  void *s = cairo_image_surface_create_for_data(buf, fmt, w, h, eff_stride);
  if (s == NULL) {
    free(buf);
    return linux_null_boxed();
  }
  if (cairo_surface_status(s) != 0 ||
      cairo_surface_set_user_data(s, &mbt_cairo_data_key, buf, free) != 0) {
    cairo_surface_destroy(s);
    free(buf);
    return linux_null_boxed();
  }
  return linux_wrap_boxed(s, cairo_gobject_surface_get_type(), NULL, NULL, 1);
}

MOONBIT_FFI_EXPORT void mbt_cairo_surface_flush(void *s_h) {
  void *s = linux_unwrap_boxed(s_h);
  if (s != NULL) { cairo_surface_flush(s); }
}

MOONBIT_FFI_EXPORT void mbt_cairo_surface_mark_dirty(void *s_h) {
  void *s = linux_unwrap_boxed(s_h);
  if (s != NULL) { cairo_surface_mark_dirty(s); }
}

MOONBIT_FFI_EXPORT int32_t mbt_cairo_image_surface_get_width(void *s_h) {
  void *s = linux_unwrap_boxed(s_h);
  return s != NULL ? cairo_image_surface_get_width(s) : 0;
}

MOONBIT_FFI_EXPORT int32_t mbt_cairo_image_surface_get_height(void *s_h) {
  void *s = linux_unwrap_boxed(s_h);
  return s != NULL ? cairo_image_surface_get_height(s) : 0;
}

MOONBIT_FFI_EXPORT int32_t mbt_cairo_image_surface_get_stride(void *s_h) {
  void *s = linux_unwrap_boxed(s_h);
  return s != NULL ? cairo_image_surface_get_stride(s) : 0;
}

MOONBIT_FFI_EXPORT moonbit_bytes_t mbt_cairo_image_surface_data_bytes(void *s_h) {
  void *s = linux_unwrap_boxed(s_h);
  if (s == NULL) { return linux_null_bytes(); }
  cairo_surface_flush(s);
  int32_t h = cairo_image_surface_get_height(s);
  int32_t stride = cairo_image_surface_get_stride(s);
  unsigned char *data = cairo_image_surface_get_data(s);
  if (data == NULL || stride <= 0 || h <= 0 ||
      (size_t)stride > SIZE_MAX / (size_t)h) {
    return moonbit_make_bytes(0, 0);
  }
  size_t total = (size_t)h * (size_t)stride;
  if (total > (size_t)INT32_MAX) {
    return moonbit_make_bytes(0, 0);
  }
  moonbit_bytes_t out = moonbit_make_bytes((int32_t)total, 0);
  memcpy(out, data, total);
  return out;
}

MOONBIT_FFI_EXPORT int32_t mbt_cairo_image_surface_copy_pixels_to(
    void *s_h, void *dst_ptr, int32_t dst_len) {
  void *s = linux_unwrap_boxed(s_h);
  if (s == NULL || dst_ptr == NULL || dst_len <= 0) { return 0; }
  cairo_surface_flush(s);
  int32_t h = cairo_image_surface_get_height(s);
  int32_t stride = cairo_image_surface_get_stride(s);
  unsigned char *data = cairo_image_surface_get_data(s);
  if (data == NULL || stride <= 0 || h <= 0 ||
      (size_t)stride > SIZE_MAX / (size_t)h) {
    return 0;
  }
  size_t total = (size_t)h * (size_t)stride;
  size_t n = total < (size_t)dst_len ? total : (size_t)dst_len;
  if (n > (size_t)INT32_MAX) {
    n = (size_t)INT32_MAX;
  }
  memcpy(dst_ptr, data, n);
  return (int32_t)n;
}

MOONBIT_FFI_EXPORT int32_t mbt_cairo_image_surface_write_pixels(
    void *s_h, moonbit_bytes_t pixels) {
  void *s = linux_unwrap_boxed(s_h);
  if (s == NULL || pixels == NULL) { return 0; }
  const void *src = linux_bytes_ptr(pixels);
  size_t src_len = linux_bytes_len(pixels);
  if (src == NULL || src_len == 0) { return 0; }
  cairo_surface_flush(s);
  int32_t h = cairo_image_surface_get_height(s);
  int32_t stride = cairo_image_surface_get_stride(s);
  unsigned char *data = cairo_image_surface_get_data(s);
  if (data == NULL || stride <= 0 || h <= 0 ||
      (size_t)stride > SIZE_MAX / (size_t)h) {
    return 0;
  }
  size_t total = (size_t)h * (size_t)stride;
  size_t n = src_len < total ? src_len : total;
  if (n > (size_t)INT32_MAX) {
    n = (size_t)INT32_MAX;
  }
  memcpy(data, src, n);
  cairo_surface_mark_dirty(s);
  return (int32_t)n;
}

MOONBIT_FFI_EXPORT int32_t mbt_cairo_surface_write_to_png(void *s_h,
                                                          moonbit_string_t path) {
  void *s = linux_unwrap_boxed(s_h);
  char *u = linux_string_to_utf8(path);
  int32_t st = 3;
  if (s != NULL && u != NULL) {
    LINUX_GIL_RELEASE_SCOPE;
    st = cairo_surface_write_to_png(s, u);
  }
  free(u);
  return st;
}

MOONBIT_FFI_EXPORT void *mbt_cairo_create_from_surface(void *s_h) {
  void *s = linux_unwrap_boxed(s_h);
  if (s == NULL) { return linux_null_boxed(); }
  void *cr = cairo_create(s);
  if (cr == NULL) { return linux_null_boxed(); }
  return linux_wrap_boxed(cr, cairo_gobject_context_get_type(), NULL, NULL, 1);
}

MOONBIT_FFI_EXPORT void mbt_cairo_draw_curve_to(void *cr_h, double x1, double y1,
                                                double x2, double y2,
                                                double x3, double y3) {
  void *cr = linux_unwrap_boxed(cr_h);
  if (cr != NULL) { cairo_curve_to(cr, x1, y1, x2, y2, x3, y3); }
}

MOONBIT_FFI_EXPORT void mbt_cairo_draw_rel_curve_to(void *cr_h, double dx1,
                                                    double dy1, double dx2,
                                                    double dy2, double dx3,
                                                    double dy3) {
  void *cr = linux_unwrap_boxed(cr_h);
  if (cr != NULL) { cairo_rel_curve_to(cr, dx1, dy1, dx2, dy2, dx3, dy3); }
}

MOONBIT_FFI_EXPORT void mbt_cairo_draw_arc_negative(void *cr_h, double xc,
                                                    double yc, double radius,
                                                    double angle1,
                                                    double angle2) {
  void *cr = linux_unwrap_boxed(cr_h);
  if (cr != NULL) { cairo_arc_negative(cr, xc, yc, radius, angle1, angle2); }
}

MOONBIT_FFI_EXPORT void mbt_cairo_draw_clip(void *cr_h) {
  void *cr = linux_unwrap_boxed(cr_h);
  if (cr != NULL) { cairo_clip(cr); }
}

MOONBIT_FFI_EXPORT void mbt_cairo_draw_clip_preserve(void *cr_h) {
  void *cr = linux_unwrap_boxed(cr_h);
  if (cr != NULL) { cairo_clip_preserve(cr); }
}

MOONBIT_FFI_EXPORT void mbt_cairo_draw_reset_clip(void *cr_h) {
  void *cr = linux_unwrap_boxed(cr_h);
  if (cr != NULL) { cairo_reset_clip(cr); }
}

MOONBIT_FFI_EXPORT void mbt_cairo_draw_translate(void *cr_h, double tx,
                                                 double ty) {
  void *cr = linux_unwrap_boxed(cr_h);
  if (cr != NULL) { cairo_translate(cr, tx, ty); }
}

MOONBIT_FFI_EXPORT void mbt_cairo_draw_scale(void *cr_h, double sx, double sy) {
  void *cr = linux_unwrap_boxed(cr_h);
  if (cr != NULL) { cairo_scale(cr, sx, sy); }
}

MOONBIT_FFI_EXPORT void mbt_cairo_draw_rotate(void *cr_h, double angle) {
  void *cr = linux_unwrap_boxed(cr_h);
  if (cr != NULL) { cairo_rotate(cr, angle); }
}

MOONBIT_FFI_EXPORT void mbt_cairo_draw_identity_matrix(void *cr_h) {
  void *cr = linux_unwrap_boxed(cr_h);
  if (cr != NULL) { cairo_identity_matrix(cr); }
}

MOONBIT_FFI_EXPORT void mbt_cairo_draw_transform(void *cr_h, double xx,
                                                 double yx, double xy,
                                                 double yy, double x0,
                                                 double y0) {
  void *cr = linux_unwrap_boxed(cr_h);
  if (cr != NULL) {
    mbt_cairo_matrix_t m = {xx, yx, xy, yy, x0, y0};
    cairo_transform(cr, &m);
  }
}

MOONBIT_FFI_EXPORT void mbt_cairo_draw_set_matrix(void *cr_h, double xx,
                                                  double yx, double xy,
                                                  double yy, double x0,
                                                  double y0) {
  void *cr = linux_unwrap_boxed(cr_h);
  if (cr != NULL) {
    mbt_cairo_matrix_t m = {xx, yx, xy, yy, x0, y0};
    cairo_set_matrix(cr, &m);
  }
}

MOONBIT_FFI_EXPORT void mbt_cairo_draw_get_matrix(void *cr_h, double *out6) {
  void *cr = linux_unwrap_boxed(cr_h);
  if (cr != NULL && out6 != NULL) {
    mbt_cairo_matrix_t m = {1.0, 0.0, 0.0, 1.0, 0.0, 0.0};
    cairo_get_matrix(cr, &m);
    out6[0] = m.xx;
    out6[1] = m.yx;
    out6[2] = m.xy;
    out6[3] = m.yy;
    out6[4] = m.x0;
    out6[5] = m.y0;
  }
}

MOONBIT_FFI_EXPORT void mbt_cairo_matrix_init_rotate(double radians,
                                                     double *out6) {
  if (out6 != NULL) {
    mbt_cairo_matrix_t m = {1.0, 0.0, 0.0, 1.0, 0.0, 0.0};
    cairo_matrix_init_rotate(&m, radians);
    out6[0] = m.xx;
    out6[1] = m.yx;
    out6[2] = m.xy;
    out6[3] = m.yy;
    out6[4] = m.x0;
    out6[5] = m.y0;
  }
}

MOONBIT_FFI_EXPORT void *mbt_cairo_pattern_create_linear(double x0, double y0,
                                                         double x1, double y1) {
  void *p = cairo_pattern_create_linear(x0, y0, x1, y1);
  if (p == NULL) { return linux_null_boxed(); }
  return linux_wrap_boxed(p, cairo_gobject_pattern_get_type(), NULL, NULL, 1);
}

MOONBIT_FFI_EXPORT void *mbt_cairo_pattern_create_radial(double cx0, double cy0,
                                                         double r0, double cx1,
                                                         double cy1,
                                                         double r1) {
  void *p = cairo_pattern_create_radial(cx0, cy0, r0, cx1, cy1, r1);
  if (p == NULL) { return linux_null_boxed(); }
  return linux_wrap_boxed(p, cairo_gobject_pattern_get_type(), NULL, NULL, 1);
}

MOONBIT_FFI_EXPORT void mbt_cairo_pattern_add_color_stop_rgb(
    void *p_h, double offset, double r, double g, double b) {
  void *p = linux_unwrap_boxed(p_h);
  if (p != NULL) { cairo_pattern_add_color_stop_rgb(p, offset, r, g, b); }
}

MOONBIT_FFI_EXPORT void mbt_cairo_pattern_add_color_stop_rgba(
    void *p_h, double offset, double r, double g, double b, double a) {
  void *p = linux_unwrap_boxed(p_h);
  if (p != NULL) { cairo_pattern_add_color_stop_rgba(p, offset, r, g, b, a); }
}

MOONBIT_FFI_EXPORT void mbt_cairo_draw_set_source(void *cr_h, void *p_h) {
  void *cr = linux_unwrap_boxed(cr_h);
  void *p = linux_unwrap_boxed(p_h);
  if (cr != NULL && p != NULL) { cairo_set_source(cr, p); }
}

MOONBIT_FFI_EXPORT void mbt_cairo_draw_set_source_surface(void *cr_h, void *s_h,
                                                          double x, double y) {
  void *cr = linux_unwrap_boxed(cr_h);
  void *s = linux_unwrap_boxed(s_h);
  if (cr != NULL && s != NULL) { cairo_set_source_surface(cr, s, x, y); }
}

MOONBIT_FFI_EXPORT void mbt_cairo_draw_set_operator(void *cr_h, int32_t op) {
  void *cr = linux_unwrap_boxed(cr_h);
  if (cr != NULL) { cairo_set_operator(cr, op); }
}

MOONBIT_FFI_EXPORT void mbt_cairo_draw_set_dash(void *cr_h,
                                                const double *dashes,
                                                int32_t n, double offset) {
  void *cr = linux_unwrap_boxed(cr_h);
  if (cr != NULL) { cairo_set_dash(cr, dashes, n, offset); }
}

MOONBIT_FFI_EXPORT void mbt_cairo_draw_set_line_cap(void *cr_h, int32_t cap) {
  void *cr = linux_unwrap_boxed(cr_h);
  if (cr != NULL) { cairo_set_line_cap(cr, cap); }
}

MOONBIT_FFI_EXPORT void mbt_cairo_draw_set_line_join(void *cr_h, int32_t join) {
  void *cr = linux_unwrap_boxed(cr_h);
  if (cr != NULL) { cairo_set_line_join(cr, join); }
}

MOONBIT_FFI_EXPORT void mbt_cairo_draw_set_fill_rule(void *cr_h, int32_t rule) {
  void *cr = linux_unwrap_boxed(cr_h);
  if (cr != NULL) { cairo_set_fill_rule(cr, rule); }
}

MOONBIT_FFI_EXPORT void mbt_cairo_draw_paint_with_alpha(void *cr_h,
                                                        double alpha) {
  void *cr = linux_unwrap_boxed(cr_h);
  if (cr != NULL) { cairo_paint_with_alpha(cr, alpha); }
}

MOONBIT_FFI_EXPORT void mbt_cairo_draw_mask_surface(void *cr_h, void *s_h,
                                                    double sx, double sy) {
  void *cr = linux_unwrap_boxed(cr_h);
  void *s = linux_unwrap_boxed(s_h);
  if (cr != NULL && s != NULL) { cairo_mask_surface(cr, s, sx, sy); }
}

MOONBIT_FFI_EXPORT void mbt_cairo_draw_push_group(void *cr_h) {
  void *cr = linux_unwrap_boxed(cr_h);
  if (cr != NULL) { cairo_push_group(cr); }
}

MOONBIT_FFI_EXPORT void mbt_cairo_draw_pop_group_to_source(void *cr_h) {
  void *cr = linux_unwrap_boxed(cr_h);
  if (cr != NULL) { cairo_pop_group_to_source(cr); }
}
