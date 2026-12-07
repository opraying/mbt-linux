/*
 * Headerless Pango / HarfBuzz / FontConfig / PangoFc C extensions.
 *
 * Uses stable ABI prototypes and lazy dlopen + dlsym(RTLD_DEFAULT, ...)
 * so macOS host builds and minimal Linux linkers stay clean without adding
 * -lharfbuzz / -lfontconfig / -lpangoft2-1.0 link flags.
 */
#define _GNU_SOURCE
#include <dlfcn.h>
#include <errno.h>
#include <fcntl.h>
#include <limits.h>
#include <moonbit.h>
#include <pthread.h>
#include <stddef.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

_Static_assert(sizeof(void *) == 8 && sizeof(size_t) == 8, "LP64 required");

#include "../LinuxRuntime/runtime.h"

/* Core libpango-1.0 / gobject symbols (already linked by Pango). */
void g_object_unref(void *obj);
int g_type_check_instance_is_a(void *instance, size_t iface_type);
size_t pango_glyph_item_get_type(void);
void *pango_glyph_item_copy(void *orig);
void pango_glyph_item_free(void *item);
size_t pango_glyph_string_get_type(void);
void *pango_glyph_string_copy(void *str);
void pango_glyph_string_free(void *str);
size_t pango_item_get_type(void);
void *pango_item_copy(void *item);
void pango_item_free(void *item);
void *pango_font_description_copy(const void *desc);
void pango_font_description_free(void *desc);
void *pango_font_map_create_context(void *fontmap);
void *pango_context_get_font_map(void *context);
void *pango_context_get_font_description(void *context);
void *pango_layout_new(void *context);
void pango_layout_set_text(void *layout, const char *text, int32_t length);
void pango_layout_set_font_description(void *layout, const void *desc);
void pango_layout_set_width(void *layout, int32_t width);
void pango_layout_set_wrap(void *layout, int32_t wrap);
void pango_layout_get_extents(void *layout, void *ink_rect, void *logical_rect);
int32_t pango_layout_get_baseline(void *layout);
int32_t pango_layout_get_line_count(void *layout);
void *pango_layout_get_iter(void *layout);
void pango_layout_iter_free(void *iter);
int pango_layout_iter_next_line(void *iter);
void pango_layout_iter_get_line_extents(void *iter, void *ink_rect,
                                        void *logical_rect);
int32_t pango_layout_iter_get_baseline(void *iter);
void *pango_layout_iter_get_line_readonly(void *iter);
void *pango_layout_iter_get_run(void *iter);
void *pango_layout_iter_get_run_readonly(void *iter);
void pango_font_map_changed(void *fontmap);

typedef struct {
  int32_t x;
  int32_t y;
  int32_t width;
  int32_t height;
} mbt_pango_rect_t;

/* ABI-stable mirror structs verified against Pango 1.52 / GLib 2.80. */
typedef struct mbt_gslist {
  void *data;
  struct mbt_gslist *next;
} mbt_gslist_t;

typedef struct {
  uint32_t glyph;
  int32_t width;
  int32_t x_offset;
  int32_t y_offset;
  uint32_t attr; /* bit 0: is_cluster_start */
} mbt_pango_glyph_info_t;

typedef struct {
  int32_t num_glyphs;
  mbt_pango_glyph_info_t *glyphs;
  int32_t *log_clusters;
  int32_t space;
} mbt_pango_glyph_string_t;

typedef struct {
  void *layout;
  int32_t start_index;
  int32_t length;
  mbt_gslist_t *runs;
} mbt_pango_layout_line_t;

typedef struct {
  void *item;
  void *glyphs;
} mbt_pango_glyph_item_t;

typedef struct {
  int32_t offset;      /* 0 */
  int32_t length;      /* 4 */
  int32_t num_chars;   /* 8 (+ 4 pad) */
  void *shape_engine;  /* 16: PangoAnalysis.shape_engine */
  void *lang_engine;   /* 24: PangoAnalysis.lang_engine */
  void *font;          /* 32: PangoAnalysis.font */
} mbt_pango_item_t;

_Static_assert(offsetof(mbt_gslist_t, next) == 8, "GSList.next LP64");
_Static_assert(sizeof(mbt_pango_glyph_info_t) == 20, "PangoGlyphInfo sizeof");
_Static_assert(offsetof(mbt_pango_glyph_info_t, attr) == 16,
               "PangoGlyphInfo.attr LP64");
_Static_assert(offsetof(mbt_pango_glyph_string_t, glyphs) == 8 &&
                   offsetof(mbt_pango_glyph_string_t, log_clusters) == 16,
               "PangoGlyphString LP64");
_Static_assert(offsetof(mbt_pango_layout_line_t, runs) == 16,
               "PangoLayoutLine.runs LP64");
_Static_assert(offsetof(mbt_pango_glyph_item_t, glyphs) == 8,
               "PangoGlyphItem.glyphs LP64");
_Static_assert(offsetof(mbt_pango_item_t, font) == 32,
               "PangoItem.analysis.font LP64");

/* Lazy symbol lookup via RTLD_DEFAULT + dlopen fallbacks. */
static pthread_mutex_t mbt_pango_ext_mu = PTHREAD_MUTEX_INITIALIZER;
static void *mbt_dl_hb = NULL;
static void *mbt_dl_fc = NULL;
static void *mbt_dl_pangoft2 = NULL;
static void *mbt_dl_pangocairo = NULL;
static void *mbt_dl_pango = NULL;

static void *mbt_resolve_sym(const char *name, void **cache_handle,
                             const char *so_linux, const char *so_darwin) {
  void *sym = dlsym(RTLD_DEFAULT, name);
  if (sym != NULL) {
    return sym;
  }
  if (cache_handle == NULL) {
    return NULL;
  }
  pthread_mutex_lock(&mbt_pango_ext_mu);
  if (*cache_handle == NULL) {
#ifdef __APPLE__
    const char *path = so_darwin;
#else
    const char *path = so_linux;
#endif
    if (path != NULL) {
      *cache_handle = dlopen(path, RTLD_LAZY | RTLD_LOCAL);
    }
  }
  void *h = *cache_handle;
  pthread_mutex_unlock(&mbt_pango_ext_mu);
  if (h != NULL) {
    sym = dlsym(h, name);
  }
  return sym;
}

typedef void *(*fn_pango_font_get_hb_font_t)(void *);
typedef int (*fn_hb_ot_metrics_get_position_t)(void *, uint32_t, int32_t *);
typedef void (*fn_hb_font_get_scale_t)(void *, int32_t *, int32_t *);
typedef void *(*fn_fc_config_get_current_t)(void);
typedef int (*fn_fc_config_app_font_add_file_t)(void *, const unsigned char *);
typedef size_t (*fn_pango_fc_font_map_get_type_t)(void);
typedef void (*fn_pango_fc_font_map_config_changed_t)(void *);
typedef void *(*fn_pango_fc_font_map_get_config_t)(void *);
typedef void (*fn_pango_fc_font_map_set_config_t)(void *, void *);
typedef void *(*fn_pango_ft2_font_map_new_t)(void);
typedef void *(*fn_pango_cairo_font_map_get_default_t)(void);

/* Track temporary font files created by register_app_font_bytes for cleanup. */
static char **mbt_temp_font_paths = NULL;
static size_t mbt_temp_font_count = 0;
static size_t mbt_temp_font_cap = 0;
static int mbt_atexit_registered = 0;

static void mbt_cleanup_temp_fonts(void) {
  pthread_mutex_lock(&mbt_pango_ext_mu);
  for (size_t i = 0; i < mbt_temp_font_count; i++) {
    if (mbt_temp_font_paths[i] != NULL) {
      unlink(mbt_temp_font_paths[i]);
      free(mbt_temp_font_paths[i]);
    }
  }
  free(mbt_temp_font_paths);
  mbt_temp_font_paths = NULL;
  mbt_temp_font_count = 0;
  mbt_temp_font_cap = 0;
  pthread_mutex_unlock(&mbt_pango_ext_mu);
}

static void mbt_track_temp_font(const char *path) {
  pthread_mutex_lock(&mbt_pango_ext_mu);
  if (!mbt_atexit_registered) {
    atexit(mbt_cleanup_temp_fonts);
    mbt_atexit_registered = 1;
  }
  if (mbt_temp_font_count == mbt_temp_font_cap) {
    size_t ncap = mbt_temp_font_cap == 0 ? 8 : mbt_temp_font_cap * 2;
    char **narr =
        (char **)realloc(mbt_temp_font_paths, ncap * sizeof(char *));
    if (narr == NULL) {
      pthread_mutex_unlock(&mbt_pango_ext_mu);
      return;
    }
    mbt_temp_font_paths = narr;
    mbt_temp_font_cap = ncap;
  }
  mbt_temp_font_paths[mbt_temp_font_count++] = strdup(path);
  pthread_mutex_unlock(&mbt_pango_ext_mu);
}

static void mbt_refresh_fc_font_map(void *fm, void *fc_cfg) {
  if (fm == NULL) {
    return;
  }
  fn_pango_fc_font_map_get_type_t get_fc_type =
      (fn_pango_fc_font_map_get_type_t)mbt_resolve_sym(
          "pango_fc_font_map_get_type", &mbt_dl_pangoft2, "libpangoft2-1.0.so.0",
          "libpangoft2-1.0.0.dylib");
  if (get_fc_type == NULL) {
    return;
  }
  size_t fc_type = get_fc_type();
  if (fc_type == 0 || !g_type_check_instance_is_a(fm, fc_type)) {
    return;
  }
  fn_pango_fc_font_map_get_config_t get_cfg =
      (fn_pango_fc_font_map_get_config_t)mbt_resolve_sym(
          "pango_fc_font_map_get_config", &mbt_dl_pangoft2,
          "libpangoft2-1.0.so.0", "libpangoft2-1.0.0.dylib");
  fn_pango_fc_font_map_set_config_t set_cfg =
      (fn_pango_fc_font_map_set_config_t)mbt_resolve_sym(
          "pango_fc_font_map_set_config", &mbt_dl_pangoft2,
          "libpangoft2-1.0.so.0", "libpangoft2-1.0.0.dylib");
  fn_pango_fc_font_map_config_changed_t cfg_changed =
      (fn_pango_fc_font_map_config_changed_t)mbt_resolve_sym(
          "pango_fc_font_map_config_changed", &mbt_dl_pangoft2,
          "libpangoft2-1.0.so.0", "libpangoft2-1.0.0.dylib");
  if (fc_cfg != NULL && set_cfg != NULL &&
      (get_cfg == NULL || get_cfg(fm) != fc_cfg)) {
    set_cfg(fm, fc_cfg);
  }
  if (cfg_changed != NULL) {
    cfg_changed(fm);
  }
  pango_font_map_changed(fm);
}

static int32_t mbt_fc_add_font_path(const char *path, void *target_fm) {
  if (path == NULL || path[0] == '\0') {
    return 0;
  }
  fn_fc_config_get_current_t fc_cur =
      (fn_fc_config_get_current_t)mbt_resolve_sym(
          "FcConfigGetCurrent", &mbt_dl_fc, "libfontconfig.so.1",
          "libfontconfig.1.dylib");
  fn_fc_config_app_font_add_file_t fc_add =
      (fn_fc_config_app_font_add_file_t)mbt_resolve_sym(
          "FcConfigAppFontAddFile", &mbt_dl_fc, "libfontconfig.so.1",
          "libfontconfig.1.dylib");
  if (fc_add == NULL) {
    return 0;
  }
  void *cfg = fc_cur != NULL ? fc_cur() : NULL;
  int ok = fc_add(cfg, (const unsigned char *)path);
  if (!ok) {
    return 0;
  }
  if (cfg == NULL && fc_cur != NULL) {
    cfg = fc_cur();
  }
  if (target_fm != NULL) {
    mbt_refresh_fc_font_map(target_fm, cfg);
  } else {
    /* Refresh default PangoCairo font map if pangocairo is already loaded. */
    fn_pango_cairo_font_map_get_default_t cairo_def =
        (fn_pango_cairo_font_map_get_default_t)dlsym(
            RTLD_DEFAULT, "pango_cairo_font_map_get_default");
    if (cairo_def != NULL) {
      mbt_refresh_fc_font_map(cairo_def(), cfg);
    }
  }
  return 1;
}

MOONBIT_FFI_EXPORT int32_t mbt_pango_font_hb_metric(void *font_h, uint32_t tag,
                                                    int32_t *out_val) {
  void *font = linux_unwrap_gobject(font_h);
  if (font == NULL || out_val == NULL || Moonbit_array_length(out_val) < 1) {
    return 0;
  }
  fn_pango_font_get_hb_font_t get_hb =
      (fn_pango_font_get_hb_font_t)mbt_resolve_sym(
          "pango_font_get_hb_font", &mbt_dl_pango, "libpango-1.0.so.0",
          "libpango-1.0.0.dylib");
  fn_hb_ot_metrics_get_position_t get_pos =
      (fn_hb_ot_metrics_get_position_t)mbt_resolve_sym(
          "hb_ot_metrics_get_position", &mbt_dl_hb, "libharfbuzz.so.0",
          "libharfbuzz.0.dylib");
  if (get_hb == NULL || get_pos == NULL) {
    return 0;
  }
  int32_t pos = 0;
  int ok = 0;
  {
    LINUX_GIL_RELEASE_SCOPE;
    void *hb = get_hb(font);
    if (hb != NULL) {
      ok = get_pos(hb, tag, &pos);
    }
  }
  if (ok) {
    out_val[0] = pos;
    return 1;
  }
  return 0;
}

MOONBIT_FFI_EXPORT void mbt_pango_font_hb_scale(void *font_h,
                                                int32_t *out_xy) {
  if (out_xy == NULL || Moonbit_array_length(out_xy) < 2) {
    return;
  }
  out_xy[0] = 0;
  out_xy[1] = 0;
  void *font = linux_unwrap_gobject(font_h);
  if (font == NULL) {
    return;
  }
  fn_pango_font_get_hb_font_t get_hb =
      (fn_pango_font_get_hb_font_t)mbt_resolve_sym(
          "pango_font_get_hb_font", &mbt_dl_pango, "libpango-1.0.so.0",
          "libpango-1.0.0.dylib");
  fn_hb_font_get_scale_t get_scale =
      (fn_hb_font_get_scale_t)mbt_resolve_sym(
          "hb_font_get_scale", &mbt_dl_hb, "libharfbuzz.so.0",
          "libharfbuzz.0.dylib");
  if (get_hb == NULL || get_scale == NULL) {
    return;
  }
  int32_t xs = 0, ys = 0;
  {
    LINUX_GIL_RELEASE_SCOPE;
    void *hb = get_hb(font);
    if (hb != NULL) {
      get_scale(hb, &xs, &ys);
    }
  }
  out_xy[0] = xs;
  out_xy[1] = ys;
}

MOONBIT_FFI_EXPORT int32_t mbt_pango_register_app_font_file(
    moonbit_string_t path) {
  LINUX_STR_TMP(u, path);
  if (u == NULL) {
    return 0;
  }
  int32_t ok = 0;
  {
    LINUX_GIL_RELEASE_SCOPE;
    ok = mbt_fc_add_font_path(u, NULL);
  }
  return ok;
}

MOONBIT_FFI_EXPORT int32_t mbt_pango_register_app_font_bytes(
    moonbit_bytes_t data) {
  const uint8_t *ptr = (const uint8_t *)linux_bytes_ptr(data);
  size_t len = linux_bytes_len(data);
  if (ptr == NULL || len == 0) {
    return 0;
  }
  const char *tmpdir = getenv("TMPDIR");
  if (tmpdir == NULL || tmpdir[0] == '\0') {
    tmpdir = "/tmp";
  }
  char tmpl[512];
  int n = snprintf(tmpl, sizeof(tmpl), "%s/mbt_app_font_XXXXXX", tmpdir);
  if (n <= 0 || (size_t)n >= sizeof(tmpl)) {
    return 0;
  }
  int32_t ok = 0;
  moonbit_incref(data);
  {
    LINUX_GIL_RELEASE_SCOPE;
#if defined(__linux__)
    int fd = mkostemp(tmpl, O_CLOEXEC);
#else
    int fd = mkstemp(tmpl);
    if (fd >= 0) {
      int fd_flags = fcntl(fd, F_GETFD);
      if (fd_flags >= 0) {
        (void)fcntl(fd, F_SETFD, fd_flags | FD_CLOEXEC);
      }
    }
#endif
    if (fd >= 0) {
      size_t off = 0;
      int write_ok = 1;
      while (off < len) {
        ssize_t w = write(fd, ptr + off, len - off);
        if (w < 0) {
          if (errno == EINTR) {
            continue;
          }
          write_ok = 0;
          break;
        }
        if (w == 0) {
          write_ok = 0;
          break;
        }
        off += (size_t)w;
      }
      close(fd);
      if (write_ok) {
        ok = mbt_fc_add_font_path(tmpl, NULL);
      }
      if (ok) {
        mbt_track_temp_font(tmpl);
      } else {
        unlink(tmpl);
      }
    }
  }
  moonbit_decref(data);
  return ok;
}

MOONBIT_FFI_EXPORT int32_t mbt_pango_font_map_add_app_font_file(
    void *fm_h, moonbit_string_t path) {
  void *fm = linux_unwrap_gobject(fm_h);
  LINUX_STR_TMP(u, path);
  if (fm == NULL || u == NULL) {
    return 0;
  }
  int32_t ok = 0;
  {
    LINUX_GIL_RELEASE_SCOPE;
    ok = mbt_fc_add_font_path(u, fm);
  }
  return ok;
}

MOONBIT_FFI_EXPORT void *mbt_pango_ft2_font_map_new(void) {
  fn_pango_ft2_font_map_new_t fn_new =
      (fn_pango_ft2_font_map_new_t)mbt_resolve_sym(
          "pango_ft2_font_map_new", &mbt_dl_pangoft2, "libpangoft2-1.0.so.0",
          "libpangoft2-1.0.0.dylib");
  if (fn_new == NULL) {
    return NULL;
  }
  void *fm = NULL;
  {
    LINUX_GIL_RELEASE_SCOPE;
    fm = fn_new();
  }
  return linux_wrap_gobject_full(fm);
}

MOONBIT_FFI_EXPORT int32_t mbt_pango_glyph_string_num_glyphs(void *gs_h) {
  mbt_pango_glyph_string_t *gs =
      (mbt_pango_glyph_string_t *)linux_unwrap_boxed(gs_h);
  return gs != NULL ? gs->num_glyphs : 0;
}

MOONBIT_FFI_EXPORT int32_t mbt_pango_glyph_string_glyph_at(void *gs_h,
                                                           int32_t idx,
                                                           int32_t *out5) {
  mbt_pango_glyph_string_t *gs =
      (mbt_pango_glyph_string_t *)linux_unwrap_boxed(gs_h);
  if (gs == NULL || out5 == NULL || Moonbit_array_length(out5) < 5 || idx < 0 ||
      idx >= gs->num_glyphs || gs->glyphs == NULL) {
    return 0;
  }
  const mbt_pango_glyph_info_t *gi = &gs->glyphs[idx];
  out5[0] = (int32_t)gi->glyph;
  out5[1] = gi->width;
  out5[2] = gi->x_offset;
  out5[3] = gi->y_offset;
  out5[4] = (gi->attr & 1u) != 0 ? 1 : 0;
  return 1;
}

MOONBIT_FFI_EXPORT int32_t mbt_pango_glyph_string_log_cluster_at(
    void *gs_h, int32_t idx, int32_t *out_cluster) {
  mbt_pango_glyph_string_t *gs =
      (mbt_pango_glyph_string_t *)linux_unwrap_boxed(gs_h);
  if (gs == NULL || out_cluster == NULL ||
      Moonbit_array_length(out_cluster) < 1 || idx < 0 ||
      idx >= gs->num_glyphs || gs->log_clusters == NULL) {
    return 0;
  }
  out_cluster[0] = gs->log_clusters[idx];
  return 1;
}

MOONBIT_FFI_EXPORT int32_t mbt_pango_glyph_info_fields(void *gi_h,
                                                       int32_t *out5) {
  const mbt_pango_glyph_info_t *gi =
      (const mbt_pango_glyph_info_t *)linux_unwrap_boxed(gi_h);
  if (gi == NULL || out5 == NULL || Moonbit_array_length(out5) < 5) {
    return 0;
  }
  out5[0] = (int32_t)gi->glyph;
  out5[1] = gi->width;
  out5[2] = gi->x_offset;
  out5[3] = gi->y_offset;
  out5[4] = (gi->attr & 1u) != 0 ? 1 : 0;
  return 1;
}

MOONBIT_FFI_EXPORT int32_t mbt_pango_layout_line_run_count(void *line_h) {
  mbt_pango_layout_line_t *line =
      (mbt_pango_layout_line_t *)linux_unwrap_boxed(line_h);
  if (line == NULL) {
    return 0;
  }
  int32_t count = 0;
  for (mbt_gslist_t *it = line->runs; it != NULL; it = it->next) {
    count++;
  }
  return count;
}

MOONBIT_FFI_EXPORT void *mbt_pango_layout_line_run_at(void *line_h,
                                                      int32_t idx) {
  mbt_pango_layout_line_t *line =
      (mbt_pango_layout_line_t *)linux_unwrap_boxed(line_h);
  if (line == NULL || idx < 0) {
    return NULL;
  }
  int32_t i = 0;
  for (mbt_gslist_t *it = line->runs; it != NULL; it = it->next) {
    if (i == idx) {
      if (it->data == NULL) {
        return NULL;
      }
      return linux_wrap_boxed(it->data, pango_glyph_item_get_type(),
                              (void *)pango_glyph_item_copy,
                              (void *)pango_glyph_item_free, 0);
    }
    i++;
  }
  return NULL;
}

MOONBIT_FFI_EXPORT void *mbt_pango_layout_iter_get_run_ext(void *iter_h) {
  void *iter = linux_unwrap_boxed(iter_h);
  if (iter == NULL) {
    return NULL;
  }
  void *run = NULL;
  {
    LINUX_GIL_RELEASE_SCOPE;
    run = pango_layout_iter_get_run(iter);
  }
  if (run == NULL) {
    return NULL;
  }
  return linux_wrap_boxed(run, pango_glyph_item_get_type(),
                          (void *)pango_glyph_item_copy,
                          (void *)pango_glyph_item_free, 0);
}

MOONBIT_FFI_EXPORT void *mbt_pango_layout_iter_get_run_readonly_ext(
    void *iter_h) {
  void *iter = linux_unwrap_boxed(iter_h);
  if (iter == NULL) {
    return NULL;
  }
  void *run = NULL;
  {
    LINUX_GIL_RELEASE_SCOPE;
    run = pango_layout_iter_get_run_readonly(iter);
  }
  if (run == NULL) {
    return NULL;
  }
  return linux_wrap_boxed(run, pango_glyph_item_get_type(),
                          (void *)pango_glyph_item_copy,
                          (void *)pango_glyph_item_free, 0);
}

MOONBIT_FFI_EXPORT void *mbt_pango_glyph_item_glyphs(void *gi_h) {
  mbt_pango_glyph_item_t *gi =
      (mbt_pango_glyph_item_t *)linux_unwrap_boxed(gi_h);
  if (gi == NULL || gi->glyphs == NULL) {
    return NULL;
  }
  return linux_wrap_boxed(gi->glyphs, pango_glyph_string_get_type(),
                          (void *)pango_glyph_string_copy,
                          (void *)pango_glyph_string_free, 0);
}

MOONBIT_FFI_EXPORT void *mbt_pango_glyph_item_item(void *gi_h) {
  mbt_pango_glyph_item_t *gi =
      (mbt_pango_glyph_item_t *)linux_unwrap_boxed(gi_h);
  if (gi == NULL || gi->item == NULL) {
    return NULL;
  }
  return linux_wrap_boxed(gi->item, pango_item_get_type(),
                          (void *)pango_item_copy, (void *)pango_item_free, 0);
}

MOONBIT_FFI_EXPORT int32_t mbt_pango_item_metrics(void *item_h, int32_t *out3) {
  const mbt_pango_item_t *item =
      (const mbt_pango_item_t *)linux_unwrap_boxed(item_h);
  if (item == NULL || out3 == NULL || Moonbit_array_length(out3) < 3) {
    return 0;
  }
  out3[0] = item->offset;
  out3[1] = item->length;
  out3[2] = item->num_chars;
  return 1;
}

MOONBIT_FFI_EXPORT void *mbt_pango_item_font(void *item_h) {
  const mbt_pango_item_t *item =
      (const mbt_pango_item_t *)linux_unwrap_boxed(item_h);
  if (item == NULL || item->font == NULL) {
    return NULL;
  }
  return linux_wrap_gobject_none(item->font);
}

/* --- P4-1 Fast batched Pango layout / line measurement (1 FFI hop) -------- */

static void mbt_pango_measure_layout_core(void *layout, double *out4,
                                          int32_t *out_lines) {
  mbt_pango_rect_t logical = {0, 0, 0, 0};
  pango_layout_get_extents(layout, NULL, &logical);
  int32_t line_count = pango_layout_get_line_count(layout);
  int32_t baseline = pango_layout_get_baseline(layout);
  double width = (double)logical.width / 1024.0;
  double height = (double)logical.height / 1024.0;
  double ascent = (double)(baseline - logical.y) / 1024.0;
  double descent = (double)((logical.y + logical.height) - baseline) / 1024.0;

  if (line_count > 1) {
    void *iter = pango_layout_get_iter(layout);
    if (iter != NULL) {
      mbt_pango_rect_t lr = {0, 0, 0, 0};
      pango_layout_iter_get_line_extents(iter, NULL, &lr);
      int32_t first_base = pango_layout_iter_get_baseline(iter);
      ascent = (double)(first_base - lr.y) / 1024.0;
      int32_t last_base = first_base;
      mbt_pango_rect_t last_lr = lr;
      while (pango_layout_iter_next_line(iter)) {
        pango_layout_iter_get_line_extents(iter, NULL, &last_lr);
        last_base = pango_layout_iter_get_baseline(iter);
      }
      descent = (double)((last_lr.y + last_lr.height) - last_base) / 1024.0;
      pango_layout_iter_free(iter);
    }
  }
  if (ascent < 0.0) {
    ascent = 0.0;
  }
  if (descent < 0.0) {
    descent = 0.0;
  }
  out4[0] = width;
  out4[1] = height;
  out4[2] = ascent;
  out4[3] = descent;
  if (out_lines != NULL) {
    out_lines[0] = line_count;
  }
}

static inline int32_t mbt_pango_px_to_units(double px) {
  if (!(px >= 0.0)) {
    return -1;
  }
  if (px > 2097151.0) {
    return INT32_MAX;
  }
  return (int32_t)(px * 1024.0 + 0.5);
}

MOONBIT_FFI_EXPORT int32_t mbt_pango_layout_measure_metrics(
    void *layout_h, double *out4, int32_t *out_lines) {
  void *layout = linux_unwrap_gobject(layout_h);
  if (layout == NULL || out4 == NULL || Moonbit_array_length(out4) < 4) {
    return 0;
  }
  int has_lines = (out_lines != NULL && Moonbit_array_length(out_lines) >= 1);
  double tmp4[4] = {0.0, 0.0, 0.0, 0.0};
  int32_t tmp_lines = 0;
  {
    LINUX_GIL_RELEASE_SCOPE;
    mbt_pango_measure_layout_core(layout, tmp4, &tmp_lines);
  }
  memcpy(out4, tmp4, sizeof(tmp4));
  if (has_lines) {
    out_lines[0] = tmp_lines;
  }
  return 1;
}

/*
 * Measure every line of `layout` in 1 FFI hop without allocating per-line
 * MoonBit LayoutLine/Rectangle wrappers.
 *
 * Output layout per line (40 bytes, little-endian):
 *   offset  0: f64 width (px)
 *   offset  8: f64 height (px)
 *   offset 16: f64 ascent (px)
 *   offset 24: f64 descent (px)
 *   offset 32: i32 start_index (UTF-8 byte offset)
 *   offset 36: i32 length (UTF-8 byte length)
 */
MOONBIT_FFI_EXPORT moonbit_bytes_t mbt_pango_layout_measure_lines_bytes(
    void *layout_h) {
  void *layout = linux_unwrap_gobject(layout_h);
  if (layout == NULL) {
    return moonbit_make_bytes_raw(0);
  }
  int32_t n = 0;
  uint8_t *tmp = NULL;
  size_t total = 0;
  {
    LINUX_GIL_RELEASE_SCOPE;
    n = pango_layout_get_line_count(layout);
    if (n > 0 && (size_t)n <= (size_t)INT32_MAX / 40u) {
      total = (size_t)n * 40u;
      tmp = (uint8_t *)malloc(total);
      if (tmp != NULL) {
        void *iter = pango_layout_get_iter(layout);
        int32_t idx = 0;
        if (iter != NULL) {
          do {
            if (idx >= n) {
              break;
            }
            mbt_pango_rect_t lr = {0, 0, 0, 0};
            pango_layout_iter_get_line_extents(iter, NULL, &lr);
            int32_t base = pango_layout_iter_get_baseline(iter);
            mbt_pango_layout_line_t *ll =
                (mbt_pango_layout_line_t *)pango_layout_iter_get_line_readonly(
                    iter);
            double vals[4];
            vals[0] = (double)lr.width / 1024.0;
            vals[1] = (double)lr.height / 1024.0;
            vals[2] = (double)(base - lr.y) / 1024.0;
            vals[3] = (double)((lr.y + lr.height) - base) / 1024.0;
            if (vals[2] < 0.0) {
              vals[2] = 0.0;
            }
            if (vals[3] < 0.0) {
              vals[3] = 0.0;
            }
            int32_t start_idx = ll != NULL ? ll->start_index : 0;
            int32_t byte_len = ll != NULL ? ll->length : 0;
            uint8_t *slot = tmp + (size_t)idx * 40u;
            memcpy(slot + 0, vals, 32u);
            memcpy(slot + 32, &start_idx, 4u);
            memcpy(slot + 36, &byte_len, 4u);
            idx++;
          } while (pango_layout_iter_next_line(iter));
          pango_layout_iter_free(iter);
        }
        total = (size_t)idx * 40u;
      }
    }
  }
  if (tmp == NULL || total == 0) {
    free(tmp);
    return moonbit_make_bytes_raw(0);
  }
  moonbit_bytes_t out = moonbit_make_bytes_raw((int32_t)total);
  memcpy(out, tmp, total);
  free(tmp);
  return out;
}

MOONBIT_FFI_EXPORT int32_t mbt_pango_context_measure_text(
    void *ctx_h, moonbit_string_t text, void *font_h, double max_width_px,
    int32_t wrap_mode, double *out4, int32_t *out_lines) {
  void *ctx = linux_unwrap_gobject(ctx_h);
  void *font = font_h != NULL ? linux_unwrap_boxed(font_h) : NULL;
  if (ctx == NULL || out4 == NULL || Moonbit_array_length(out4) < 4) {
    return 0;
  }
  int has_lines = (out_lines != NULL && Moonbit_array_length(out_lines) >= 1);
  LINUX_STR_TMP(utf8, text);
  const char *cstr = utf8 != NULL ? utf8 : "";
  void *font_copy = font != NULL ? pango_font_description_copy(font) : NULL;
  double tmp4[4] = {0.0, 0.0, 0.0, 0.0};
  int32_t tmp_lines = 0;
  {
    LINUX_GIL_RELEASE_SCOPE;
    void *layout = pango_layout_new(ctx);
    if (layout != NULL) {
      if (font_copy != NULL) {
        pango_layout_set_font_description(layout, font_copy);
      }
      int32_t pango_w = mbt_pango_px_to_units(max_width_px);
      if (pango_w >= 0) {
        pango_layout_set_width(layout, pango_w);
        pango_layout_set_wrap(layout, wrap_mode);
      } else {
        pango_layout_set_width(layout, -1);
      }
      pango_layout_set_text(layout, cstr, -1);
      mbt_pango_measure_layout_core(layout, tmp4, &tmp_lines);
      g_object_unref(layout);
    }
  }
  if (font_copy != NULL) {
    pango_font_description_free(font_copy);
  }
  memcpy(out4, tmp4, sizeof(tmp4));
  if (has_lines) {
    out_lines[0] = tmp_lines;
  }
  return 1;
}

MOONBIT_FFI_EXPORT int32_t mbt_pango_context_measure_text_batch(
    void *ctx_h, void *texts_arr, void *font_h, double max_width_px,
    int32_t wrap_mode, double *out4n, int32_t *out_lines_n, int32_t count) {
  void *ctx = linux_unwrap_gobject(ctx_h);
  void *font = font_h != NULL ? linux_unwrap_boxed(font_h) : NULL;
  if (ctx == NULL || texts_arr == NULL || out4n == NULL || out_lines_n == NULL ||
      count <= 0) {
    return 0;
  }
  int32_t max_from_out4 = Moonbit_array_length(out4n) / 4;
  int32_t max_from_lines = Moonbit_array_length(out_lines_n);
  if (count > max_from_out4) {
    count = max_from_out4;
  }
  if (count > max_from_lines) {
    count = max_from_lines;
  }
  if (count <= 0) {
    return 0;
  }
  char **strv = linux_strv_from_mbt(texts_arr);
  if (strv == NULL) {
    return 0;
  }
  int32_t actual_count = 0;
  while (actual_count < count && strv[actual_count] != NULL) {
    actual_count++;
  }
  if (actual_count <= 0) {
    linux_strv_free_temp(strv);
    return 0;
  }
  double *tmp4n = (double *)calloc((size_t)actual_count * 4u, sizeof(double));
  int32_t *tmp_lines = (int32_t *)calloc((size_t)actual_count, sizeof(int32_t));
  if (tmp4n == NULL || tmp_lines == NULL) {
    free(tmp4n);
    free(tmp_lines);
    linux_strv_free_temp(strv);
    return 0;
  }
  void *font_copy = font != NULL ? pango_font_description_copy(font) : NULL;
  int32_t measured = 0;
  {
    LINUX_GIL_RELEASE_SCOPE;
    void *layout = pango_layout_new(ctx);
    if (layout != NULL) {
      if (font_copy != NULL) {
        pango_layout_set_font_description(layout, font_copy);
      }
      int32_t pango_w = mbt_pango_px_to_units(max_width_px);
      if (pango_w >= 0) {
        pango_layout_set_width(layout, pango_w);
        pango_layout_set_wrap(layout, wrap_mode);
      } else {
        pango_layout_set_width(layout, -1);
      }
      for (int32_t i = 0; i < actual_count; i++) {
        pango_layout_set_text(layout, strv[i], -1);
        mbt_pango_measure_layout_core(layout, &tmp4n[(size_t)i * 4u],
                                      &tmp_lines[i]);
        measured++;
      }
      g_object_unref(layout);
    }
  }
  if (font_copy != NULL) {
    pango_font_description_free(font_copy);
  }
  if (measured > 0) {
    memcpy(out4n, tmp4n, (size_t)measured * 4u * sizeof(double));
    memcpy(out_lines_n, tmp_lines, (size_t)measured * sizeof(int32_t));
  }
  free(tmp4n);
  free(tmp_lines);
  linux_strv_free_temp(strv);
  return measured;
}

/* --- P4-3 Scoped-GIL multi-thread Pango batch shaper ----------------------
 *
 * PangoFontMap, PangoContext, and PangoLayout are not cross-thread shared.
 * Each worker thread in the lazy persistent pool owns its own PangoFontMap
 * (pango_cairo_font_map_new() with pango_ft2_font_map_new() fallback),
 * PangoContext, and PangoLayout, and shapes disjoint batches under MoonBit
 * Scoped-GIL release (LINUX_GIL_RELEASE_SCOPE) with zero MoonBit RC traffic
 * on worker threads.
 */

typedef void *(*fn_pango_cairo_font_map_new_t)(void);
typedef size_t (*fn_pango_cairo_font_map_get_type_t)(void);
typedef double (*fn_pango_cairo_font_map_get_res_t)(void *);
typedef void (*fn_pango_cairo_font_map_set_res_t)(void *, double);
typedef double (*fn_pango_cairo_ctx_get_res_t)(void *);
typedef void (*fn_pango_cairo_ctx_set_res_t)(void *, double);
typedef size_t (*fn_pango_ft2_font_map_get_type_t)(void);

#define MBT_PANGO_MAX_WORKERS 8

typedef struct {
  int32_t active;
  uint64_t gen;
  char **strv;
  int32_t count;
  const void *font_template;
  double max_width_px;
  int32_t wrap_mode;
  double dpi;
  int32_t prefer_ft2;
  double *out4n;
  int32_t *out_lines_n;
  int32_t next_idx;
  int32_t chunk_size;
  int32_t target_workers;
  int32_t finished_workers;
  int32_t measured_count;
} mbt_pango_job_t;

static pthread_mutex_t s_pango_dispatch_mu = PTHREAD_MUTEX_INITIALIZER;
static pthread_mutex_t s_pango_pool_mu = PTHREAD_MUTEX_INITIALIZER;
static pthread_mutex_t s_pango_fm_init_mu = PTHREAD_MUTEX_INITIALIZER;
static pthread_cond_t s_pango_job_cv = PTHREAD_COND_INITIALIZER;
static pthread_cond_t s_pango_done_cv = PTHREAD_COND_INITIALIZER;

static pthread_t s_pango_workers[MBT_PANGO_MAX_WORKERS];
static int32_t s_pango_worker_count = 0;
static mbt_pango_job_t s_pango_job;

static int32_t mbt_pango_default_threads(void) {
  long n = sysconf(_SC_NPROCESSORS_ONLN);
  if (n < 1) {
    return 1;
  }
  if (n > MBT_PANGO_MAX_WORKERS) {
    return MBT_PANGO_MAX_WORKERS;
  }
  return (int32_t)n;
}

typedef struct {
  void *fm;
  void *ctx;
  void *layout;
  int32_t is_cairo;
  double dpi;
} mbt_pango_worker_state_t;

static int mbt_pango_worker_ensure_state(mbt_pango_worker_state_t *ws,
                                         int32_t prefer_ft2, double dpi) {
  int want_cairo = !prefer_ft2;
  if (ws->layout != NULL && ws->is_cairo == want_cairo) {
    if (ws->is_cairo && dpi > 0.0 && ws->dpi != dpi) {
      fn_pango_cairo_ctx_set_res_t fn_set_ctx_res =
          (fn_pango_cairo_ctx_set_res_t)mbt_resolve_sym(
              "pango_cairo_context_set_resolution", &mbt_dl_pangocairo,
              "libpangocairo-1.0.so.0", "libpangocairo-1.0.0.dylib");
      if (fn_set_ctx_res != NULL) {
        fn_set_ctx_res(ws->ctx, dpi);
        ws->dpi = dpi;
      }
    }
    return 1;
  }

  /* Serialize FontMap/FontConfig init across workers to avoid FcInit races. */
  pthread_mutex_lock(&s_pango_fm_init_mu);
  if (ws->layout != NULL) {
    g_object_unref(ws->layout);
    ws->layout = NULL;
  }
  if (ws->ctx != NULL) {
    g_object_unref(ws->ctx);
    ws->ctx = NULL;
  }
  if (ws->fm != NULL) {
    g_object_unref(ws->fm);
    ws->fm = NULL;
  }

  void *fm = NULL;
  int32_t is_cairo = 0;
  if (!prefer_ft2) {
    fn_pango_cairo_font_map_new_t fn_cairo_new =
        (fn_pango_cairo_font_map_new_t)mbt_resolve_sym(
            "pango_cairo_font_map_new", &mbt_dl_pangocairo,
            "libpangocairo-1.0.so.0", "libpangocairo-1.0.0.dylib");
    if (fn_cairo_new != NULL) {
      fm = fn_cairo_new();
      if (fm != NULL) {
        is_cairo = 1;
        if (dpi > 0.0) {
          fn_pango_cairo_font_map_set_res_t fn_set_res =
              (fn_pango_cairo_font_map_set_res_t)mbt_resolve_sym(
                  "pango_cairo_font_map_set_resolution", &mbt_dl_pangocairo,
                  "libpangocairo-1.0.so.0", "libpangocairo-1.0.0.dylib");
          if (fn_set_res != NULL) {
            fn_set_res(fm, dpi);
          }
        }
      }
    }
  }
  if (fm == NULL) {
    fn_pango_ft2_font_map_new_t fn_ft2_new =
        (fn_pango_ft2_font_map_new_t)mbt_resolve_sym(
            "pango_ft2_font_map_new", &mbt_dl_pangoft2, "libpangoft2-1.0.so.0",
            "libpangoft2-1.0.0.dylib");
    if (fn_ft2_new != NULL) {
      fm = fn_ft2_new();
      is_cairo = 0;
    }
  }
  if (fm != NULL) {
    ws->fm = fm;
    ws->ctx = pango_font_map_create_context(fm);
    if (ws->ctx != NULL) {
      if (is_cairo && dpi > 0.0) {
        fn_pango_cairo_ctx_set_res_t fn_set_ctx_res =
            (fn_pango_cairo_ctx_set_res_t)mbt_resolve_sym(
                "pango_cairo_context_set_resolution", &mbt_dl_pangocairo,
                "libpangocairo-1.0.so.0", "libpangocairo-1.0.0.dylib");
        if (fn_set_ctx_res != NULL) {
          fn_set_ctx_res(ws->ctx, dpi);
        }
      }
      ws->layout = pango_layout_new(ws->ctx);
    }
    ws->is_cairo = is_cairo;
    ws->dpi = dpi;
  }
  pthread_mutex_unlock(&s_pango_fm_init_mu);
  return ws->layout != NULL ? 1 : 0;
}

static void *mbt_pango_worker_main(void *arg) {
  int32_t worker_id = (int32_t)(intptr_t)arg;
  mbt_pango_worker_state_t ws;
  memset(&ws, 0, sizeof(ws));
  uint64_t seen_gen = 0;

  for (;;) {
    pthread_mutex_lock(&s_pango_pool_mu);
    while (!s_pango_job.active || s_pango_job.gen == seen_gen ||
           worker_id >= s_pango_job.target_workers) {
      pthread_cond_wait(&s_pango_job_cv, &s_pango_pool_mu);
    }
    seen_gen = s_pango_job.gen;
    char **strv = s_pango_job.strv;
    int32_t count = s_pango_job.count;
    const void *font_tpl = s_pango_job.font_template;
    double max_width_px = s_pango_job.max_width_px;
    int32_t wrap_mode = s_pango_job.wrap_mode;
    double dpi = s_pango_job.dpi;
    int32_t prefer_ft2 = s_pango_job.prefer_ft2;
    double *out4n = s_pango_job.out4n;
    int32_t *out_lines_n = s_pango_job.out_lines_n;
    int32_t chunk = s_pango_job.chunk_size;
    pthread_mutex_unlock(&s_pango_pool_mu);

    int32_t local_measured = 0;
    if (mbt_pango_worker_ensure_state(&ws, prefer_ft2, dpi)) {
      void *local_font =
          font_tpl != NULL ? pango_font_description_copy(font_tpl) : NULL;
      pango_layout_set_font_description(ws.layout, local_font);
      int32_t pango_w = mbt_pango_px_to_units(max_width_px);
      if (pango_w >= 0) {
        pango_layout_set_width(ws.layout, pango_w);
        pango_layout_set_wrap(ws.layout, wrap_mode);
      } else {
        pango_layout_set_width(ws.layout, -1);
      }

      for (;;) {
        pthread_mutex_lock(&s_pango_pool_mu);
        int32_t start = s_pango_job.next_idx;
        if (start >= count) {
          pthread_mutex_unlock(&s_pango_pool_mu);
          break;
        }
        int32_t end = start + chunk;
        if (end > count) {
          end = count;
        }
        s_pango_job.next_idx = end;
        pthread_mutex_unlock(&s_pango_pool_mu);

        for (int32_t i = start; i < end; i++) {
          const char *s = strv[i] != NULL ? strv[i] : "";
          pango_layout_set_text(ws.layout, s, -1);
          mbt_pango_measure_layout_core(ws.layout, &out4n[(size_t)i * 4u],
                                        &out_lines_n[i]);
          local_measured++;
        }
      }

      pango_layout_set_font_description(ws.layout, NULL);
      if (local_font != NULL) {
        pango_font_description_free(local_font);
      }
    }

    pthread_mutex_lock(&s_pango_pool_mu);
    s_pango_job.measured_count += local_measured;
    s_pango_job.finished_workers++;
    if (s_pango_job.finished_workers >= s_pango_job.target_workers) {
      s_pango_job.active = 0;
      pthread_cond_signal(&s_pango_done_cv);
    }
    pthread_mutex_unlock(&s_pango_pool_mu);
  }
  return NULL;
}

static int32_t mbt_pango_ensure_workers(int32_t want) {
  if (want < 1) {
    want = 1;
  }
  if (want > MBT_PANGO_MAX_WORKERS) {
    want = MBT_PANGO_MAX_WORKERS;
  }
  pthread_mutex_lock(&s_pango_pool_mu);
  while (s_pango_worker_count < want) {
    int32_t id = s_pango_worker_count;
    if (pthread_create(&s_pango_workers[id], NULL, mbt_pango_worker_main,
                       (void *)(intptr_t)id) != 0) {
      break;
    }
    pthread_detach(s_pango_workers[id]);
    s_pango_worker_count++;
  }
  int32_t avail = s_pango_worker_count;
  pthread_mutex_unlock(&s_pango_pool_mu);
  return avail;
}

static int32_t mbt_pango_detect_ctx_backend(void *ctx, double *out_dpi) {
  if (ctx == NULL) {
    return 0; /* default: PangoCairoFontMap */
  }
  void *fm = pango_context_get_font_map(ctx);
  if (fm != NULL) {
    fn_pango_ft2_font_map_get_type_t fn_ft2_gt =
        (fn_pango_ft2_font_map_get_type_t)mbt_resolve_sym(
            "pango_ft2_font_map_get_type", &mbt_dl_pangoft2,
            "libpangoft2-1.0.so.0", "libpangoft2-1.0.0.dylib");
    if (fn_ft2_gt != NULL && g_type_check_instance_is_a(fm, fn_ft2_gt())) {
      return 1; /* caller uses PangoFT2FontMap */
    }
    fn_pango_cairo_font_map_get_type_t fn_cairo_gt =
        (fn_pango_cairo_font_map_get_type_t)mbt_resolve_sym(
            "pango_cairo_font_map_get_type", &mbt_dl_pangocairo,
            "libpangocairo-1.0.so.0", "libpangocairo-1.0.0.dylib");
    if (fn_cairo_gt != NULL && g_type_check_instance_is_a(fm, fn_cairo_gt())) {
      fn_pango_cairo_ctx_get_res_t fn_ctx_res =
          (fn_pango_cairo_ctx_get_res_t)mbt_resolve_sym(
              "pango_cairo_context_get_resolution", &mbt_dl_pangocairo,
              "libpangocairo-1.0.so.0", "libpangocairo-1.0.0.dylib");
      if (fn_ctx_res != NULL) {
        double r = fn_ctx_res(ctx);
        if (r > 0.0) {
          *out_dpi = r;
          return 0;
        }
      }
      fn_pango_cairo_font_map_get_res_t fn_fm_res =
          (fn_pango_cairo_font_map_get_res_t)mbt_resolve_sym(
              "pango_cairo_font_map_get_resolution", &mbt_dl_pangocairo,
              "libpangocairo-1.0.so.0", "libpangocairo-1.0.0.dylib");
      if (fn_fm_res != NULL) {
        double r = fn_fm_res(fm);
        if (r > 0.0) {
          *out_dpi = r;
        }
      }
      return 0;
    }
  }
  return 0;
}

MOONBIT_FFI_EXPORT int32_t mbt_pango_parallel_thread_count(void) {
  return mbt_pango_default_threads();
}

MOONBIT_FFI_EXPORT int32_t mbt_pango_measure_text_batch_parallel(
    void *ctx_h, void *texts_arr, void *font_h, double max_width_px,
    int32_t wrap_mode, int32_t num_threads, double dpi, double *out4n,
    int32_t *out_lines_n, int32_t count) {
  if (texts_arr == NULL || out4n == NULL || out_lines_n == NULL || count <= 0) {
    return 0;
  }
  int32_t max_from_out4 = Moonbit_array_length(out4n) / 4;
  int32_t max_from_lines = Moonbit_array_length(out_lines_n);
  if (count > max_from_out4) {
    count = max_from_out4;
  }
  if (count > max_from_lines) {
    count = max_from_lines;
  }
  if (count <= 0) {
    return 0;
  }
  void *ctx = ctx_h != NULL ? linux_unwrap_gobject(ctx_h) : NULL;
  const void *font = font_h != NULL ? linux_unwrap_boxed(font_h) : NULL;
  if (font == NULL && ctx != NULL) {
    font = pango_context_get_font_description(ctx);
  }
  void *font_copy = font != NULL ? pango_font_description_copy(font) : NULL;
  char **strv = linux_strv_from_mbt(texts_arr);
  if (strv == NULL) {
    if (font_copy != NULL) {
      pango_font_description_free(font_copy);
    }
    return 0;
  }

  int32_t actual_count = 0;
  while (actual_count < count && strv[actual_count] != NULL) {
    actual_count++;
  }
  if (actual_count <= 0) {
    if (font_copy != NULL) {
      pango_font_description_free(font_copy);
    }
    linux_strv_free_temp(strv);
    return 0;
  }

  double *tmp4n = (double *)calloc((size_t)actual_count * 4u, sizeof(double));
  int32_t *tmp_lines = (int32_t *)calloc((size_t)actual_count, sizeof(int32_t));
  if (tmp4n == NULL || tmp_lines == NULL) {
    free(tmp4n);
    free(tmp_lines);
    if (font_copy != NULL) {
      pango_font_description_free(font_copy);
    }
    linux_strv_free_temp(strv);
    return 0;
  }

  int32_t want = num_threads > 0 ? num_threads : mbt_pango_default_threads();
  if (want > actual_count) {
    want = actual_count;
  }
  if (want > MBT_PANGO_MAX_WORKERS) {
    want = MBT_PANGO_MAX_WORKERS;
  }

  int32_t measured = 0;
  {
    LINUX_GIL_RELEASE_SCOPE;

    double eff_dpi = dpi > 0.0 ? dpi : 96.0;
    int32_t prefer_ft2 = mbt_pango_detect_ctx_backend(ctx, &eff_dpi);

    if (want <= 1 && ctx != NULL) {
      void *layout = pango_layout_new(ctx);
      if (layout != NULL) {
        if (font_copy != NULL) {
          pango_layout_set_font_description(layout, font_copy);
        }
        int32_t pango_w = mbt_pango_px_to_units(max_width_px);
        if (pango_w >= 0) {
          pango_layout_set_width(layout, pango_w);
          pango_layout_set_wrap(layout, wrap_mode);
        } else {
          pango_layout_set_width(layout, -1);
        }
        for (int32_t i = 0; i < actual_count; i++) {
          pango_layout_set_text(layout, strv[i], -1);
          mbt_pango_measure_layout_core(layout, &tmp4n[(size_t)i * 4u],
                                        &tmp_lines[i]);
          measured++;
        }
        g_object_unref(layout);
      }
    } else {
      pthread_mutex_lock(&s_pango_dispatch_mu);
      int32_t avail = mbt_pango_ensure_workers(want);
      if (avail <= 0) {
        pthread_mutex_unlock(&s_pango_dispatch_mu);
      } else {
        int32_t use_workers = want < avail ? want : avail;
        int32_t chunk = actual_count / (use_workers * 4);
        if (chunk < 1) {
          chunk = 1;
        }
        if (chunk > 32) {
          chunk = 32;
        }
        pthread_mutex_lock(&s_pango_pool_mu);
        s_pango_job.strv = strv;
        s_pango_job.count = actual_count;
        s_pango_job.font_template = font_copy;
        s_pango_job.max_width_px = max_width_px;
        s_pango_job.wrap_mode = wrap_mode;
        s_pango_job.dpi = eff_dpi;
        s_pango_job.prefer_ft2 = prefer_ft2;
        s_pango_job.out4n = tmp4n;
        s_pango_job.out_lines_n = tmp_lines;
        s_pango_job.next_idx = 0;
        s_pango_job.chunk_size = chunk;
        s_pango_job.target_workers = use_workers;
        s_pango_job.finished_workers = 0;
        s_pango_job.measured_count = 0;
        s_pango_job.gen++;
        s_pango_job.active = 1;
        pthread_cond_broadcast(&s_pango_job_cv);
        while (s_pango_job.finished_workers < use_workers) {
          pthread_cond_wait(&s_pango_done_cv, &s_pango_pool_mu);
        }
        measured = s_pango_job.measured_count;
        pthread_mutex_unlock(&s_pango_pool_mu);
        pthread_mutex_unlock(&s_pango_dispatch_mu);
      }
    }
  }

  if (font_copy != NULL) {
    pango_font_description_free(font_copy);
  }
  if (measured > 0) {
    memcpy(out4n, tmp4n, (size_t)actual_count * 4u * sizeof(double));
    memcpy(out_lines_n, tmp_lines, (size_t)actual_count * sizeof(int32_t));
  }
  free(tmp4n);
  free(tmp_lines);
  linux_strv_free_temp(strv);
  return measured;
}
