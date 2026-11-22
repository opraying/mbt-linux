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
#include <moonbit.h>
#include <pthread.h>
#include <stddef.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

_Static_assert(sizeof(void *) == 8 && sizeof(size_t) == 8, "LP64 required");

int32_t linux_gil_release(void);
void linux_gil_restore_ptr(int32_t *token);
#define LINUX_GIL_RELEASE_SCOPE                                                \
  int32_t linux_gil_tok_ __attribute__((cleanup(linux_gil_restore_ptr),        \
                                        unused)) = linux_gil_release()

void *linux_unwrap_gobject(void *wrapped);
void *linux_wrap_gobject_full(void *obj);
void *linux_wrap_gobject_none(void *obj);
void *linux_null_gobject(void);
void *linux_unwrap_boxed(void *wrapped);
void *linux_wrap_boxed(void *ptr, size_t gtype, void *copy_fn, void *free_fn,
                       int32_t transfer_full);
void *linux_null_boxed(void);
char *linux_string_to_utf8(moonbit_string_t s);
const void *linux_bytes_ptr(moonbit_bytes_t b);
size_t linux_bytes_len(moonbit_bytes_t b);

/* Core libpango-1.0 symbols (already linked by Pango). */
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
void *pango_layout_iter_get_run(void *iter);
void *pango_layout_iter_get_run_readonly(void *iter);
void pango_font_map_changed(void *fontmap);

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
  if (font == NULL || out_val == NULL) {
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
  if (out_xy == NULL) {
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
  char *u = linux_string_to_utf8(path);
  if (u == NULL) {
    return 0;
  }
  int32_t ok = 0;
  {
    LINUX_GIL_RELEASE_SCOPE;
    ok = mbt_fc_add_font_path(u, NULL);
  }
  free(u);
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
    int fd = mkstemp(tmpl);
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
  char *u = linux_string_to_utf8(path);
  if (fm == NULL || u == NULL) {
    free(u);
    return 0;
  }
  int32_t ok = 0;
  {
    LINUX_GIL_RELEASE_SCOPE;
    ok = mbt_fc_add_font_path(u, fm);
  }
  free(u);
  return ok;
}

MOONBIT_FFI_EXPORT void *mbt_pango_ft2_font_map_new(void) {
  fn_pango_ft2_font_map_new_t fn_new =
      (fn_pango_ft2_font_map_new_t)mbt_resolve_sym(
          "pango_ft2_font_map_new", &mbt_dl_pangoft2, "libpangoft2-1.0.so.0",
          "libpangoft2-1.0.0.dylib");
  if (fn_new == NULL) {
    return linux_null_gobject();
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
  if (gs == NULL || out5 == NULL || idx < 0 || idx >= gs->num_glyphs ||
      gs->glyphs == NULL) {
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
  if (gs == NULL || out_cluster == NULL || idx < 0 || idx >= gs->num_glyphs ||
      gs->log_clusters == NULL) {
    return 0;
  }
  out_cluster[0] = gs->log_clusters[idx];
  return 1;
}

MOONBIT_FFI_EXPORT int32_t mbt_pango_glyph_info_fields(void *gi_h,
                                                       int32_t *out5) {
  const mbt_pango_glyph_info_t *gi =
      (const mbt_pango_glyph_info_t *)linux_unwrap_boxed(gi_h);
  if (gi == NULL || out5 == NULL) {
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
    return linux_null_boxed();
  }
  int32_t i = 0;
  for (mbt_gslist_t *it = line->runs; it != NULL; it = it->next) {
    if (i == idx) {
      if (it->data == NULL) {
        return linux_null_boxed();
      }
      return linux_wrap_boxed(it->data, pango_glyph_item_get_type(),
                              (void *)pango_glyph_item_copy,
                              (void *)pango_glyph_item_free, 0);
    }
    i++;
  }
  return linux_null_boxed();
}

MOONBIT_FFI_EXPORT void *mbt_pango_layout_iter_get_run_ext(void *iter_h) {
  void *iter = linux_unwrap_boxed(iter_h);
  if (iter == NULL) {
    return linux_null_boxed();
  }
  void *run = NULL;
  {
    LINUX_GIL_RELEASE_SCOPE;
    run = pango_layout_iter_get_run(iter);
  }
  if (run == NULL) {
    return linux_null_boxed();
  }
  return linux_wrap_boxed(run, pango_glyph_item_get_type(),
                          (void *)pango_glyph_item_copy,
                          (void *)pango_glyph_item_free, 0);
}

MOONBIT_FFI_EXPORT void *mbt_pango_layout_iter_get_run_readonly_ext(
    void *iter_h) {
  void *iter = linux_unwrap_boxed(iter_h);
  if (iter == NULL) {
    return linux_null_boxed();
  }
  void *run = NULL;
  {
    LINUX_GIL_RELEASE_SCOPE;
    run = pango_layout_iter_get_run_readonly(iter);
  }
  if (run == NULL) {
    return linux_null_boxed();
  }
  return linux_wrap_boxed(run, pango_glyph_item_get_type(),
                          (void *)pango_glyph_item_copy,
                          (void *)pango_glyph_item_free, 0);
}

MOONBIT_FFI_EXPORT void *mbt_pango_glyph_item_glyphs(void *gi_h) {
  mbt_pango_glyph_item_t *gi =
      (mbt_pango_glyph_item_t *)linux_unwrap_boxed(gi_h);
  if (gi == NULL || gi->glyphs == NULL) {
    return linux_null_boxed();
  }
  return linux_wrap_boxed(gi->glyphs, pango_glyph_string_get_type(),
                          (void *)pango_glyph_string_copy,
                          (void *)pango_glyph_string_free, 0);
}

MOONBIT_FFI_EXPORT void *mbt_pango_glyph_item_item(void *gi_h) {
  mbt_pango_glyph_item_t *gi =
      (mbt_pango_glyph_item_t *)linux_unwrap_boxed(gi_h);
  if (gi == NULL || gi->item == NULL) {
    return linux_null_boxed();
  }
  return linux_wrap_boxed(gi->item, pango_item_get_type(),
                          (void *)pango_item_copy, (void *)pango_item_free, 0);
}

MOONBIT_FFI_EXPORT int32_t mbt_pango_item_metrics(void *item_h, int32_t *out3) {
  const mbt_pango_item_t *item =
      (const mbt_pango_item_t *)linux_unwrap_boxed(item_h);
  if (item == NULL || out3 == NULL) {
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
    return linux_null_gobject();
  }
  return linux_wrap_gobject_none(item->font);
}
