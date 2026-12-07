/*
 * Headerless Cairo 2D drawing shims bridging Cairo.Context (BoxedHandle) to
 * libcairo.so.2 without depending on C development headers.
 */
#include <moonbit.h>

#include <stddef.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>

#include "../LinuxRuntime/runtime.h"

size_t cairo_gobject_context_get_type(void);
size_t cairo_gobject_surface_get_type(void);
size_t cairo_gobject_pattern_get_type(void);
size_t cairo_gobject_region_get_type(void);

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
void *cairo_get_source(void *cr);
void cairo_pattern_set_extend(void *pattern, int32_t extend);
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
void *cairo_pop_group(void *cr);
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
void cairo_pattern_destroy(void *pattern);

void *cairo_region_create(void);
void *cairo_region_create_rectangle(const void *rectangle);
int32_t cairo_region_status(const void *region);
int32_t cairo_region_union_rectangle(void *dst, const void *rectangle);
int32_t cairo_region_is_empty(const void *region);
int32_t cairo_region_num_rectangles(const void *region);
int32_t cairo_region_contains_point(const void *region, int32_t x, int32_t y);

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
    return moonbit_make_bytes_raw(0);
  }
  size_t total = (size_t)h * (size_t)stride;
  if (total > (size_t)INT32_MAX) {
    return moonbit_make_bytes_raw(0);
  }
  moonbit_bytes_t out = moonbit_make_bytes_raw((int32_t)total);
  memcpy(out, data, total);
  return out;
}

MOONBIT_FFI_EXPORT int32_t mbt_cairo_image_surface_copy_pixels_to(
    void *s_h, void *dst_ptr, int32_t dst_len) {
  void *s = linux_unwrap_boxed(s_h);
  if (s == NULL || dst_ptr == NULL || dst_len <= 0) { return 0; }
  int32_t dst_cap = Moonbit_array_length(dst_ptr);
  if (dst_len > dst_cap) {
    dst_len = dst_cap;
  }
  if (dst_len <= 0) { return 0; }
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
  LINUX_STR_TMP(u, path);
  int32_t st = 3;
  if (s != NULL && u != NULL) {
    LINUX_GIL_RELEASE_SCOPE;
    st = cairo_surface_write_to_png(s, u);
  }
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
  if (cr != NULL && out6 != NULL && Moonbit_array_length(out6) >= 6) {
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
  if (out6 != NULL && Moonbit_array_length(out6) >= 6) {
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
  if (cr == NULL || n < 0) {
    return;
  }
  if (n > 0) {
    if (dashes == NULL) {
      return;
    }
    int32_t arr_n = Moonbit_array_length(dashes);
    if (n > arr_n) {
      n = arr_n;
    }
  }
  cairo_set_dash(cr, n > 0 ? dashes : NULL, n, offset);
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

MOONBIT_FFI_EXPORT void *mbt_cairo_draw_pop_group(void *cr_h) {
  void *cr = linux_unwrap_boxed(cr_h);
  if (cr == NULL) { return linux_null_boxed(); }
  void *p = cairo_pop_group(cr);
  if (p == NULL) { return linux_null_boxed(); }
  return linux_wrap_boxed(p, cairo_gobject_pattern_get_type(), NULL, NULL, 1);
}

MOONBIT_FFI_EXPORT void mbt_cairo_draw_pop_group_to_source(void *cr_h) {
  void *cr = linux_unwrap_boxed(cr_h);
  if (cr != NULL) { cairo_pop_group_to_source(cr); }
}

/* --- Direct RGBA8 / BGRA8 -> Cairo ARGB32 surface upload & batch replay --- */

static inline uint32_t mbt_pack_argb32_from_rgba(uint8_t r, uint8_t g,
                                                 uint8_t b, uint8_t a,
                                                 int32_t premultiplied) {
  if (!premultiplied) {
    if (a == 0) {
      return 0u;
    }
    if (a != 255) {
      uint32_t ra = (uint32_t)r * (uint32_t)a + 128u;
      uint32_t ga = (uint32_t)g * (uint32_t)a + 128u;
      uint32_t ba = (uint32_t)b * (uint32_t)a + 128u;
      r = (uint8_t)((ra + (ra >> 8)) >> 8);
      g = (uint8_t)((ga + (ga >> 8)) >> 8);
      b = (uint8_t)((ba + (ba >> 8)) >> 8);
    }
  }
  return ((uint32_t)a << 24) | ((uint32_t)r << 16) | ((uint32_t)g << 8) |
         (uint32_t)b;
}

static int32_t mbt_cairo_upload_pixels_impl(void *s, const uint8_t *src,
                                            size_t src_len, int32_t w,
                                            int32_t h, int32_t src_stride,
                                            int32_t is_bgra,
                                            int32_t premultiplied) {
  if (s == NULL || src == NULL || w <= 0 || h <= 0) {
    return 0;
  }
  cairo_surface_flush(s);
  int32_t dst_w = cairo_image_surface_get_width(s);
  int32_t dst_h = cairo_image_surface_get_height(s);
  int32_t dst_stride = cairo_image_surface_get_stride(s);
  unsigned char *dst = cairo_image_surface_get_data(s);
  if (dst == NULL || dst_w <= 0 || dst_h <= 0 || dst_stride <= 0) {
    return 0;
  }
  if (src_stride < 0) {
    return 0;
  }
  size_t min_src_stride = (size_t)w * 4u;
  size_t eff_src_stride = src_stride > 0 ? (size_t)src_stride : min_src_stride;
  if (eff_src_stride < min_src_stride || src_len < min_src_stride) {
    return 0;
  }
  int32_t copy_w = w < dst_w ? w : dst_w;
  int32_t copy_h = h < dst_h ? h : dst_h;
  if (copy_w <= 0 || copy_h <= 0) {
    return 0;
  }
  if ((size_t)copy_w > SIZE_MAX / 4u ||
      (size_t)(copy_h - 1) > SIZE_MAX / eff_src_stride) {
    return 0;
  }
  size_t row_bytes = (size_t)copy_w * 4u;
  if ((size_t)dst_stride < row_bytes ||
      (size_t)copy_h > SIZE_MAX / (size_t)dst_stride) {
    return 0;
  }
  size_t tail_off = (size_t)(copy_h - 1) * eff_src_stride;
  if (tail_off > SIZE_MAX - row_bytes) {
    return 0;
  }
  size_t needed_src = tail_off + row_bytes;
  if (src_len < needed_src) {
    return 0;
  }
  if (is_bgra && premultiplied) {
    if (eff_src_stride == (size_t)dst_stride && copy_w == dst_w) {
      size_t total = (size_t)copy_h * (size_t)dst_stride;
      memcpy(dst, src, total);
    } else {
      for (int32_t y = 0; y < copy_h; y++) {
        memcpy(dst + (size_t)y * (size_t)dst_stride,
               src + (size_t)y * eff_src_stride, row_bytes);
      }
    }
  } else {
    for (int32_t y = 0; y < copy_h; y++) {
      const uint8_t *srow = src + (size_t)y * eff_src_stride;
      uint32_t *drow =
          (uint32_t *)(void *)(dst + (size_t)y * (size_t)dst_stride);
      if (is_bgra) {
        for (int32_t x = 0; x < copy_w; x++) {
          size_t off = (size_t)x * 4u;
          uint8_t b = srow[off + 0];
          uint8_t g = srow[off + 1];
          uint8_t r = srow[off + 2];
          uint8_t a = srow[off + 3];
          drow[x] = mbt_pack_argb32_from_rgba(r, g, b, a, premultiplied);
        }
      } else {
        for (int32_t x = 0; x < copy_w; x++) {
          size_t off = (size_t)x * 4u;
          uint8_t r = srow[off + 0];
          uint8_t g = srow[off + 1];
          uint8_t b = srow[off + 2];
          uint8_t a = srow[off + 3];
          drow[x] = mbt_pack_argb32_from_rgba(r, g, b, a, premultiplied);
        }
      }
    }
  }
  cairo_surface_mark_dirty(s);
  size_t written = (size_t)copy_h * row_bytes;
  return written > (size_t)INT32_MAX ? INT32_MAX : (int32_t)written;
}

MOONBIT_FFI_EXPORT int32_t mbt_cairo_surface_upload_rgba8(
    void *s_h, moonbit_bytes_t pixels, int32_t w, int32_t h, int32_t src_stride,
    int32_t premultiplied) {
  void *s = linux_unwrap_boxed(s_h);
  if (s == NULL || pixels == NULL) {
    return 0;
  }
  const uint8_t *src = (const uint8_t *)linux_bytes_ptr(pixels);
  size_t src_len = linux_bytes_len(pixels);
  int32_t written = 0;
  {
    LINUX_GIL_LEAF_SCOPE;
    written = mbt_cairo_upload_pixels_impl(s, src, src_len, w, h, src_stride, 0,
                                           premultiplied);
  }
  return written;
}

MOONBIT_FFI_EXPORT int32_t mbt_cairo_surface_upload_bgra8(
    void *s_h, moonbit_bytes_t pixels, int32_t w, int32_t h, int32_t src_stride,
    int32_t premultiplied) {
  void *s = linux_unwrap_boxed(s_h);
  if (s == NULL || pixels == NULL) {
    return 0;
  }
  const uint8_t *src = (const uint8_t *)linux_bytes_ptr(pixels);
  size_t src_len = linux_bytes_len(pixels);
  int32_t written = 0;
  {
    LINUX_GIL_LEAF_SCOPE;
    written = mbt_cairo_upload_pixels_impl(s, src, src_len, w, h, src_stride, 1,
                                           premultiplied);
  }
  return written;
}

MOONBIT_FFI_EXPORT void *mbt_cairo_surface_from_pixels(
    moonbit_bytes_t pixels, int32_t w, int32_t h, int32_t src_stride,
    int32_t is_bgra, int32_t premultiplied) {
  if (pixels == NULL || w <= 0 || h <= 0) {
    return linux_null_boxed();
  }
  const uint8_t *src = (const uint8_t *)linux_bytes_ptr(pixels);
  size_t src_len = linux_bytes_len(pixels);
  void *s = NULL;
  {
    LINUX_GIL_LEAF_SCOPE;
    s = cairo_image_surface_create(0 /* CAIRO_FORMAT_ARGB32 */, w, h);
    if (s != NULL && cairo_surface_status(s) == 0) {
      int32_t written = mbt_cairo_upload_pixels_impl(
          s, src, src_len, w, h, src_stride, is_bgra, premultiplied);
      if (written <= 0) {
        cairo_surface_destroy(s);
        s = NULL;
      }
    } else if (s != NULL) {
      cairo_surface_destroy(s);
      s = NULL;
    }
  }
  if (s == NULL) {
    return linux_null_boxed();
  }
  return linux_wrap_boxed(s, cairo_gobject_surface_get_type(), NULL, NULL, 1);
}

static inline int mbt_read_f64(const uint8_t *buf, size_t len, size_t *pos,
                               double *out) {
  if (*pos > len || len - *pos < 8u) {
    return 0;
  }
  memcpy(out, buf + *pos, 8u);
  *pos += 8u;
  return 1;
}

static inline int mbt_read_i32(const uint8_t *buf, size_t len, size_t *pos,
                               int32_t *out) {
  if (*pos > len || len - *pos < 4u) {
    return 0;
  }
  memcpy(out, buf + *pos, 4u);
  *pos += 4u;
  return 1;
}

static inline int mbt_read_u32(const uint8_t *buf, size_t len, size_t *pos,
                               uint32_t *out) {
  if (*pos > len || len - *pos < 4u) {
    return 0;
  }
  memcpy(out, buf + *pos, 4u);
  *pos += 4u;
  return 1;
}

static void mbt_cairo_rounded_rect_path(void *cr, double x, double y, double w,
                                        double h, double radius) {
  double r = radius;
  if (r < 0.0) {
    r = 0.0;
  }
  double max_r = (w < h ? w : h) * 0.5;
  if (r > max_r) {
    r = max_r;
  }
  if (r <= 0.0) {
    cairo_rectangle(cr, x, y, w, h);
    return;
  }
  const double pi = 3.14159265358979323846;
  const double half_pi = pi * 0.5;
  cairo_new_sub_path(cr);
  cairo_arc(cr, x + w - r, y + r, r, -half_pi, 0.0);
  cairo_arc(cr, x + w - r, y + h - r, r, 0.0, half_pi);
  cairo_arc(cr, x + r, y + h - r, r, half_pi, pi);
  cairo_arc(cr, x + r, y + r, r, pi, pi + half_pi);
  cairo_close_path(cr);
}

/* Command-list opcodes matching Cairo/draw_batch.mbt. */
#define MBT_CAIRO_OP_SAVE 0x01
#define MBT_CAIRO_OP_RESTORE 0x02
#define MBT_CAIRO_OP_CLIP_RECT 0x03
#define MBT_CAIRO_OP_RESET_CLIP 0x04
#define MBT_CAIRO_OP_TRANSLATE 0x05
#define MBT_CAIRO_OP_SCALE 0x06
#define MBT_CAIRO_OP_ROTATE 0x07
#define MBT_CAIRO_OP_FILL_RECT 0x10
#define MBT_CAIRO_OP_STROKE_RECT 0x11
#define MBT_CAIRO_OP_FILL_ROUNDED_RECT 0x12
#define MBT_CAIRO_OP_STROKE_ROUNDED_RECT 0x13
#define MBT_CAIRO_OP_LINE 0x14
#define MBT_CAIRO_OP_FILL_ARC 0x15
#define MBT_CAIRO_OP_STROKE_ARC 0x16
#define MBT_CAIRO_OP_PUSH_GROUP 0x17
#define MBT_CAIRO_OP_POP_GROUP_ALPHA 0x18
#define MBT_CAIRO_OP_SET_OPERATOR 0x19
#define MBT_CAIRO_OP_FILL_LINEAR_GRADIENT_RECT 0x1A
#define MBT_CAIRO_OP_BLIT_PIXELS 0x1B
#define MBT_CAIRO_OP_SET_LINE_CAP_JOIN 0x1C

MOONBIT_FFI_EXPORT int32_t mbt_cairo_replay_draw_commands(
    void *cr_h, moonbit_bytes_t cmds) {
  void *cr = linux_unwrap_boxed(cr_h);
  if (cr == NULL || cmds == NULL) {
    return -1;
  }
  const uint8_t *buf = (const uint8_t *)linux_bytes_ptr(cmds);
  size_t len = linux_bytes_len(cmds);
  if (len == 0) {
    return 0;
  }
  if (buf == NULL) {
    return -1;
  }
  int32_t executed = 0;
  {
    LINUX_GIL_LEAF_SCOPE;
    size_t pos = 0;
    while (pos < len) {
      uint8_t op = buf[pos++];
      switch (op) {
      case MBT_CAIRO_OP_SAVE:
        cairo_save(cr);
        break;
      case MBT_CAIRO_OP_RESTORE:
        cairo_restore(cr);
        break;
      case MBT_CAIRO_OP_CLIP_RECT: {
        double x, y, w, h;
        if (!mbt_read_f64(buf, len, &pos, &x) ||
            !mbt_read_f64(buf, len, &pos, &y) ||
            !mbt_read_f64(buf, len, &pos, &w) ||
            !mbt_read_f64(buf, len, &pos, &h)) {
          return -1;
        }
        cairo_rectangle(cr, x, y, w, h);
        cairo_clip(cr);
        break;
      }
      case MBT_CAIRO_OP_RESET_CLIP:
        cairo_reset_clip(cr);
        break;
      case MBT_CAIRO_OP_TRANSLATE: {
        double tx, ty;
        if (!mbt_read_f64(buf, len, &pos, &tx) ||
            !mbt_read_f64(buf, len, &pos, &ty)) {
          return -1;
        }
        cairo_translate(cr, tx, ty);
        break;
      }
      case MBT_CAIRO_OP_SCALE: {
        double sx, sy;
        if (!mbt_read_f64(buf, len, &pos, &sx) ||
            !mbt_read_f64(buf, len, &pos, &sy)) {
          return -1;
        }
        cairo_scale(cr, sx, sy);
        break;
      }
      case MBT_CAIRO_OP_ROTATE: {
        double ang;
        if (!mbt_read_f64(buf, len, &pos, &ang)) {
          return -1;
        }
        cairo_rotate(cr, ang);
        break;
      }
      case MBT_CAIRO_OP_FILL_RECT: {
        double x, y, w, h, r, g, b, a;
        if (!mbt_read_f64(buf, len, &pos, &x) ||
            !mbt_read_f64(buf, len, &pos, &y) ||
            !mbt_read_f64(buf, len, &pos, &w) ||
            !mbt_read_f64(buf, len, &pos, &h) ||
            !mbt_read_f64(buf, len, &pos, &r) ||
            !mbt_read_f64(buf, len, &pos, &g) ||
            !mbt_read_f64(buf, len, &pos, &b) ||
            !mbt_read_f64(buf, len, &pos, &a)) {
          return -1;
        }
        cairo_set_source_rgba(cr, r, g, b, a);
        cairo_rectangle(cr, x, y, w, h);
        cairo_fill(cr);
        break;
      }
      case MBT_CAIRO_OP_STROKE_RECT: {
        double x, y, w, h, lw, r, g, b, a;
        if (!mbt_read_f64(buf, len, &pos, &x) ||
            !mbt_read_f64(buf, len, &pos, &y) ||
            !mbt_read_f64(buf, len, &pos, &w) ||
            !mbt_read_f64(buf, len, &pos, &h) ||
            !mbt_read_f64(buf, len, &pos, &lw) ||
            !mbt_read_f64(buf, len, &pos, &r) ||
            !mbt_read_f64(buf, len, &pos, &g) ||
            !mbt_read_f64(buf, len, &pos, &b) ||
            !mbt_read_f64(buf, len, &pos, &a)) {
          return -1;
        }
        cairo_set_source_rgba(cr, r, g, b, a);
        cairo_set_line_width(cr, lw);
        cairo_rectangle(cr, x, y, w, h);
        cairo_stroke(cr);
        break;
      }
      case MBT_CAIRO_OP_FILL_ROUNDED_RECT: {
        double x, y, w, h, rad, r, g, b, a;
        if (!mbt_read_f64(buf, len, &pos, &x) ||
            !mbt_read_f64(buf, len, &pos, &y) ||
            !mbt_read_f64(buf, len, &pos, &w) ||
            !mbt_read_f64(buf, len, &pos, &h) ||
            !mbt_read_f64(buf, len, &pos, &rad) ||
            !mbt_read_f64(buf, len, &pos, &r) ||
            !mbt_read_f64(buf, len, &pos, &g) ||
            !mbt_read_f64(buf, len, &pos, &b) ||
            !mbt_read_f64(buf, len, &pos, &a)) {
          return -1;
        }
        cairo_set_source_rgba(cr, r, g, b, a);
        mbt_cairo_rounded_rect_path(cr, x, y, w, h, rad);
        cairo_fill(cr);
        break;
      }
      case MBT_CAIRO_OP_STROKE_ROUNDED_RECT: {
        double x, y, w, h, rad, lw, r, g, b, a;
        if (!mbt_read_f64(buf, len, &pos, &x) ||
            !mbt_read_f64(buf, len, &pos, &y) ||
            !mbt_read_f64(buf, len, &pos, &w) ||
            !mbt_read_f64(buf, len, &pos, &h) ||
            !mbt_read_f64(buf, len, &pos, &rad) ||
            !mbt_read_f64(buf, len, &pos, &lw) ||
            !mbt_read_f64(buf, len, &pos, &r) ||
            !mbt_read_f64(buf, len, &pos, &g) ||
            !mbt_read_f64(buf, len, &pos, &b) ||
            !mbt_read_f64(buf, len, &pos, &a)) {
          return -1;
        }
        cairo_set_source_rgba(cr, r, g, b, a);
        cairo_set_line_width(cr, lw);
        mbt_cairo_rounded_rect_path(cr, x, y, w, h, rad);
        cairo_stroke(cr);
        break;
      }
      case MBT_CAIRO_OP_LINE: {
        double x1, y1, x2, y2, lw, r, g, b, a;
        if (!mbt_read_f64(buf, len, &pos, &x1) ||
            !mbt_read_f64(buf, len, &pos, &y1) ||
            !mbt_read_f64(buf, len, &pos, &x2) ||
            !mbt_read_f64(buf, len, &pos, &y2) ||
            !mbt_read_f64(buf, len, &pos, &lw) ||
            !mbt_read_f64(buf, len, &pos, &r) ||
            !mbt_read_f64(buf, len, &pos, &g) ||
            !mbt_read_f64(buf, len, &pos, &b) ||
            !mbt_read_f64(buf, len, &pos, &a)) {
          return -1;
        }
        cairo_set_source_rgba(cr, r, g, b, a);
        cairo_set_line_width(cr, lw);
        cairo_move_to(cr, x1, y1);
        cairo_line_to(cr, x2, y2);
        cairo_stroke(cr);
        break;
      }
      case MBT_CAIRO_OP_FILL_ARC: {
        double cx, cy, rad, a1, a2, r, g, b, a;
        if (!mbt_read_f64(buf, len, &pos, &cx) ||
            !mbt_read_f64(buf, len, &pos, &cy) ||
            !mbt_read_f64(buf, len, &pos, &rad) ||
            !mbt_read_f64(buf, len, &pos, &a1) ||
            !mbt_read_f64(buf, len, &pos, &a2) ||
            !mbt_read_f64(buf, len, &pos, &r) ||
            !mbt_read_f64(buf, len, &pos, &g) ||
            !mbt_read_f64(buf, len, &pos, &b) ||
            !mbt_read_f64(buf, len, &pos, &a)) {
          return -1;
        }
        cairo_set_source_rgba(cr, r, g, b, a);
        cairo_new_sub_path(cr);
        cairo_arc(cr, cx, cy, rad, a1, a2);
        cairo_fill(cr);
        break;
      }
      case MBT_CAIRO_OP_STROKE_ARC: {
        double cx, cy, rad, a1, a2, lw, r, g, b, a;
        if (!mbt_read_f64(buf, len, &pos, &cx) ||
            !mbt_read_f64(buf, len, &pos, &cy) ||
            !mbt_read_f64(buf, len, &pos, &rad) ||
            !mbt_read_f64(buf, len, &pos, &a1) ||
            !mbt_read_f64(buf, len, &pos, &a2) ||
            !mbt_read_f64(buf, len, &pos, &lw) ||
            !mbt_read_f64(buf, len, &pos, &r) ||
            !mbt_read_f64(buf, len, &pos, &g) ||
            !mbt_read_f64(buf, len, &pos, &b) ||
            !mbt_read_f64(buf, len, &pos, &a)) {
          return -1;
        }
        cairo_set_source_rgba(cr, r, g, b, a);
        cairo_set_line_width(cr, lw);
        cairo_new_sub_path(cr);
        cairo_arc(cr, cx, cy, rad, a1, a2);
        cairo_stroke(cr);
        break;
      }
      case MBT_CAIRO_OP_PUSH_GROUP:
        cairo_push_group(cr);
        break;
      case MBT_CAIRO_OP_POP_GROUP_ALPHA: {
        double alpha;
        if (!mbt_read_f64(buf, len, &pos, &alpha)) {
          return -1;
        }
        cairo_pop_group_to_source(cr);
        cairo_paint_with_alpha(cr, alpha);
        break;
      }
      case MBT_CAIRO_OP_SET_OPERATOR: {
        int32_t cop;
        if (!mbt_read_i32(buf, len, &pos, &cop)) {
          return -1;
        }
        cairo_set_operator(cr, cop);
        break;
      }
      case MBT_CAIRO_OP_SET_LINE_CAP_JOIN: {
        int32_t cap, join;
        if (!mbt_read_i32(buf, len, &pos, &cap) ||
            !mbt_read_i32(buf, len, &pos, &join)) {
          return -1;
        }
        cairo_set_line_cap(cr, cap);
        cairo_set_line_join(cr, join);
        break;
      }
      case MBT_CAIRO_OP_FILL_LINEAR_GRADIENT_RECT: {
        double x, y, w, h, rad, gx0, gy0, gx1, gy1;
        uint32_t n_stops;
        if (!mbt_read_f64(buf, len, &pos, &x) ||
            !mbt_read_f64(buf, len, &pos, &y) ||
            !mbt_read_f64(buf, len, &pos, &w) ||
            !mbt_read_f64(buf, len, &pos, &h) ||
            !mbt_read_f64(buf, len, &pos, &rad) ||
            !mbt_read_f64(buf, len, &pos, &gx0) ||
            !mbt_read_f64(buf, len, &pos, &gy0) ||
            !mbt_read_f64(buf, len, &pos, &gx1) ||
            !mbt_read_f64(buf, len, &pos, &gy1) ||
            !mbt_read_u32(buf, len, &pos, &n_stops)) {
          return -1;
        }
        if ((size_t)n_stops > (len - pos) / 40u) {
          return -1;
        }
        void *pat = cairo_pattern_create_linear(gx0, gy0, gx1, gy1);
        if (pat == NULL) {
          return -1;
        }
        for (uint32_t i = 0; i < n_stops; i++) {
          double off, r, g, b, a;
          if (!mbt_read_f64(buf, len, &pos, &off) ||
              !mbt_read_f64(buf, len, &pos, &r) ||
              !mbt_read_f64(buf, len, &pos, &g) ||
              !mbt_read_f64(buf, len, &pos, &b) ||
              !mbt_read_f64(buf, len, &pos, &a)) {
            cairo_pattern_destroy(pat);
            return -1;
          }
          cairo_pattern_add_color_stop_rgba(pat, off, r, g, b, a);
        }
        cairo_set_source(cr, pat);
        mbt_cairo_rounded_rect_path(cr, x, y, w, h, rad);
        cairo_fill(cr);
        cairo_pattern_destroy(pat);
        break;
      }
      case MBT_CAIRO_OP_BLIT_PIXELS: {
        double dx, dy, dw, dh, alpha;
        int32_t sw, sh, sstride;
        uint32_t flags, byte_len;
        if (!mbt_read_f64(buf, len, &pos, &dx) ||
            !mbt_read_f64(buf, len, &pos, &dy) ||
            !mbt_read_f64(buf, len, &pos, &dw) ||
            !mbt_read_f64(buf, len, &pos, &dh) ||
            !mbt_read_f64(buf, len, &pos, &alpha) ||
            !mbt_read_i32(buf, len, &pos, &sw) ||
            !mbt_read_i32(buf, len, &pos, &sh) ||
            !mbt_read_i32(buf, len, &pos, &sstride) ||
            !mbt_read_u32(buf, len, &pos, &flags) ||
            !mbt_read_u32(buf, len, &pos, &byte_len)) {
          return -1;
        }
        if ((size_t)byte_len > len - pos) {
          return -1;
        }
        const uint8_t *px = buf + pos;
        pos += (size_t)byte_len;
        if (sw > 0 && sh > 0 && dw > 0.0 && dh > 0.0 && alpha > 0.0) {
          int32_t is_bgra = (flags & 1u) != 0u ? 1 : 0;
          int32_t premul = (flags & 2u) != 0u ? 1 : 0;
          void *tmp = cairo_image_surface_create(0 /* ARGB32 */, sw, sh);
          if (tmp != NULL && cairo_surface_status(tmp) == 0) {
            if (mbt_cairo_upload_pixels_impl(tmp, px, (size_t)byte_len, sw, sh,
                                             sstride, is_bgra, premul) > 0) {
              cairo_save(cr);
              cairo_rectangle(cr, dx, dy, dw, dh);
              cairo_clip(cr);
              cairo_translate(cr, dx, dy);
              if (dw != (double)sw || dh != (double)sh) {
                cairo_scale(cr, dw / (double)sw, dh / (double)sh);
              }
              cairo_set_source_surface(cr, tmp, 0.0, 0.0);
              {
                void *src_pat = cairo_get_source(cr);
                if (src_pat != NULL) {
                  cairo_pattern_set_extend(src_pat, 3 /* CAIRO_EXTEND_PAD */);
                }
              }
              if (alpha >= 1.0) {
                cairo_paint(cr);
              } else {
                cairo_paint_with_alpha(cr, alpha);
              }
              cairo_restore(cr);
            }
          }
          if (tmp != NULL) {
            cairo_surface_destroy(tmp);
          }
        }
        break;
      }
      default:
        return -1;
      }
      executed++;
    }
  }
  return executed;
}

/* --- Cairo.Region (cairo_region_t, GBoxed via cairo_gobject_region_get_type) --- */

MOONBIT_FFI_EXPORT void *mbt_cairo_region_create(void) {
  void *r = cairo_region_create();
  if (r == NULL) { return linux_null_boxed(); }
  return linux_wrap_boxed(r, cairo_gobject_region_get_type(), NULL, NULL, 1);
}

MOONBIT_FFI_EXPORT void *mbt_cairo_region_create_rectangle(void *rect_h) {
  const void *rect = linux_unwrap_boxed(rect_h);
  if (rect == NULL) { return linux_null_boxed(); }
  void *r = cairo_region_create_rectangle(rect);
  if (r == NULL) { return linux_null_boxed(); }
  return linux_wrap_boxed(r, cairo_gobject_region_get_type(), NULL, NULL, 1);
}

MOONBIT_FFI_EXPORT void mbt_cairo_region_union_rectangle(void *region_h,
                                                         void *rect_h) {
  void *region = linux_unwrap_boxed(region_h);
  const void *rect = linux_unwrap_boxed(rect_h);
  if (region != NULL && rect != NULL) {
    (void)cairo_region_union_rectangle(region, rect);
  }
}

MOONBIT_FFI_EXPORT int32_t mbt_cairo_region_status(void *region_h) {
  const void *region = linux_unwrap_boxed(region_h);
  return region != NULL ? cairo_region_status(region) : 7 /* CAIRO_STATUS_NULL_POINTER */;
}

MOONBIT_FFI_EXPORT int32_t mbt_cairo_region_is_empty(void *region_h) {
  const void *region = linux_unwrap_boxed(region_h);
  return region == NULL || cairo_region_is_empty(region) != 0 ? 1 : 0;
}

MOONBIT_FFI_EXPORT int32_t mbt_cairo_region_num_rectangles(void *region_h) {
  const void *region = linux_unwrap_boxed(region_h);
  return region != NULL ? cairo_region_num_rectangles(region) : 0;
}

MOONBIT_FFI_EXPORT int32_t mbt_cairo_region_contains_point(void *region_h,
                                                           int32_t x,
                                                           int32_t y) {
  const void *region = linux_unwrap_boxed(region_h);
  return region != NULL && cairo_region_contains_point(region, x, y) != 0 ? 1 : 0;
}
