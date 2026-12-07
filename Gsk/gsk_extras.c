/*
 * Headerless Gsk4 extra C shims for value-struct field accessors (GskColorStop,
 * GskShadow) and GIR-skipped GskContainerNode::new.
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
void *linux_boxed_alloc0(size_t size);
void linux_boxed_free_gfree(void *ptr);

size_t gsk_container_node_get_type(void);
void *gsk_container_node_new(void **children, uint32_t n_children);
void *gsk_render_node_ref(void *node);
void gsk_render_node_unref(void *node);

typedef struct {
  float red;
  float green;
  float blue;
  float alpha;
} mbt_gdk_rgba_t;

typedef struct {
  float offset;
  mbt_gdk_rgba_t color;
} mbt_gsk_color_stop_t;

typedef struct {
  mbt_gdk_rgba_t color;
  float dx;
  float dy;
  float radius;
} mbt_gsk_shadow_t;

_Static_assert(sizeof(mbt_gdk_rgba_t) == 16, "GdkRGBA ABI sizeof");
_Static_assert(sizeof(mbt_gsk_color_stop_t) == 20, "GskColorStop ABI sizeof");
_Static_assert(sizeof(mbt_gsk_shadow_t) == 28, "GskShadow ABI sizeof");

static void *mbt_gsk_copy_color_stop(void *p) {
  void *d = linux_boxed_alloc0(sizeof(mbt_gsk_color_stop_t));
  if (d != NULL && p != NULL) {
    memcpy(d, p, sizeof(mbt_gsk_color_stop_t));
  }
  return d;
}

static void *mbt_gsk_copy_shadow(void *p) {
  void *d = linux_boxed_alloc0(sizeof(mbt_gsk_shadow_t));
  if (d != NULL && p != NULL) {
    memcpy(d, p, sizeof(mbt_gsk_shadow_t));
  }
  return d;
}

MOONBIT_FFI_EXPORT void *mbt_gsk_color_stop_create(float offset, float r,
                                                   float g, float b, float a) {
  mbt_gsk_color_stop_t *s =
      (mbt_gsk_color_stop_t *)linux_boxed_alloc0(sizeof(mbt_gsk_color_stop_t));
  if (s == NULL) {
    return linux_null_boxed();
  }
  s->offset = offset;
  s->color.red = r;
  s->color.green = g;
  s->color.blue = b;
  s->color.alpha = a;
  return linux_wrap_boxed(s, 0, (void *)mbt_gsk_copy_color_stop,
                          (void *)linux_boxed_free_gfree, 1);
}

MOONBIT_FFI_EXPORT int32_t mbt_gsk_color_stop_read(void *stop_h, float *out5) {
  const mbt_gsk_color_stop_t *s =
      (const mbt_gsk_color_stop_t *)linux_unwrap_boxed(stop_h);
  if (s == NULL || out5 == NULL || Moonbit_array_length(out5) < 5) {
    return 0;
  }
  out5[0] = s->offset;
  out5[1] = s->color.red;
  out5[2] = s->color.green;
  out5[3] = s->color.blue;
  out5[4] = s->color.alpha;
  return 1;
}

MOONBIT_FFI_EXPORT void *mbt_gsk_shadow_create(float r, float g, float b,
                                               float a, float dx, float dy,
                                               float radius) {
  mbt_gsk_shadow_t *sh =
      (mbt_gsk_shadow_t *)linux_boxed_alloc0(sizeof(mbt_gsk_shadow_t));
  if (sh == NULL) {
    return linux_null_boxed();
  }
  sh->color.red = r;
  sh->color.green = g;
  sh->color.blue = b;
  sh->color.alpha = a;
  sh->dx = dx;
  sh->dy = dy;
  sh->radius = radius;
  return linux_wrap_boxed(sh, 0, (void *)mbt_gsk_copy_shadow,
                          (void *)linux_boxed_free_gfree, 1);
}

MOONBIT_FFI_EXPORT int32_t mbt_gsk_shadow_read(void *sh_h, float *out7) {
  const mbt_gsk_shadow_t *sh =
      (const mbt_gsk_shadow_t *)linux_unwrap_boxed(sh_h);
  if (sh == NULL || out7 == NULL || Moonbit_array_length(out7) < 7) {
    return 0;
  }
  out7[0] = sh->color.red;
  out7[1] = sh->color.green;
  out7[2] = sh->color.blue;
  out7[3] = sh->color.alpha;
  out7[4] = sh->dx;
  out7[5] = sh->dy;
  out7[6] = sh->radius;
  return 1;
}

MOONBIT_FFI_EXPORT void *mbt_gsk_container_node_new(void *children_arr) {
  size_t n = children_arr != NULL ? (size_t)Moonbit_array_length(children_arr) : 0;
  void **ptrs = NULL;
  uint32_t valid = 0;
  if (n > 0) {
    ptrs = (void **)malloc(n * sizeof(void *));
    if (ptrs == NULL) {
      return linux_null_boxed();
    }
    void **mbt_elems = (void **)children_arr;
    for (size_t i = 0; i < n; i++) {
      void *raw = linux_unwrap_boxed(mbt_elems[i]);
      if (raw != NULL) {
        ptrs[valid++] = raw;
      }
    }
  }
  void *node = NULL;
  {
    LINUX_GIL_RELEASE_SCOPE;
    node = gsk_container_node_new(ptrs, valid);
  }
  free(ptrs);
  if (node == NULL) {
    return linux_null_boxed();
  }
  return linux_wrap_boxed(node, gsk_container_node_get_type(),
                          (void *)gsk_render_node_ref,
                          (void *)gsk_render_node_unref, 1);
}
