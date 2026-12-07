/*
 * Headerless GTK4 GtkWidgetClass vfunc + GdkPaintable/GtkAccessibleRange
 * interface vtable shims + GtkAccessible value update helpers.
 *
 * LP64 GTK 4.14 verified offsets:
 *   GtkWidgetClass (sizeof=408):
 *     map=152, unmap=160, realize=168, unrealize=176,
 *     size_allocate=200, measure=232, focus=256, snapshot=320, contains=328
 *   GtkAccessibleRangeInterface (sizeof=24):
 *     set_current_value=16
 *   GdkPaintableInterface (sizeof=64):
 *     snapshot=16, get_current_image=24, get_flags=32,
 *     get_intrinsic_width=40, get_intrinsic_height=48,
 *     get_intrinsic_aspect_ratio=56
 */
#include <moonbit.h>
#include <stddef.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>

_Static_assert(sizeof(void *) == 8 && sizeof(size_t) == 8, "LP64 required");

int32_t linux_gil_enter(void);
void linux_gil_exit_ptr(int32_t *acquired);
int32_t linux_gil_release(void);
void linux_gil_restore_ptr(int32_t *token);
#define LINUX_GIL_HOLD_SCOPE                                                   \
  int32_t linux_gil_acq_ __attribute__((cleanup(linux_gil_exit_ptr),           \
                                        unused)) = linux_gil_enter()
#define LINUX_GIL_RELEASE_SCOPE                                                \
  int32_t linux_gil_tok_ __attribute__((cleanup(linux_gil_restore_ptr),        \
                                        unused)) = linux_gil_release()

void *linux_wrap_gobject_nosink(void *obj);
void *linux_unwrap_gobject(void *wrapped);
void *g_object_ref(void *);
typedef struct linux_cb {
  void *invoke;
  void *closure;
} linux_cb;
linux_cb *linux_cb_new(void *invoke, void *closure);
void linux_cb_destroy_notify(void *data);

uint32_t g_quark_from_static_string(const char *str);
void g_type_set_qdata(size_t type, uint32_t quark, void *data);
void *g_type_get_qdata(size_t type, uint32_t quark);
size_t g_type_parent(size_t type);

void gtk_accessible_update_property_value(void *self, int32_t n_properties,
                                          int32_t *properties,
                                          const void *values);
void gtk_accessible_update_state_value(void *self, int32_t n_states,
                                       int32_t *states, const void *values);
void gtk_accessible_update_relation_value(void *self, int32_t n_relations,
                                          int32_t *relations,
                                          const void *values);
void *linux_unwrap_boxed(void *wrapped);

typedef struct {
  uint32_t installed_mask;

  void (*orig_map)(void *w);
  void (*orig_unmap)(void *w);
  void (*orig_realize)(void *w);
  void (*orig_unrealize)(void *w);
  void (*orig_size_allocate)(void *w, int w_px, int h_px, int baseline);
  void (*orig_measure)(void *w, int orient, int for_size, int *min, int *nat,
                       int *min_b, int *nat_b);
  int (*orig_focus)(void *w, int dir);
  void (*orig_snapshot)(void *w, void *snap);
  int (*orig_contains)(void *w, double x, double y);

  linux_cb *cb_map;
  linux_cb *cb_unmap;
  linux_cb *cb_realize;
  linux_cb *cb_unrealize;
  linux_cb *cb_size_allocate;
  linux_cb *cb_measure;
  linux_cb *cb_focus;
  linux_cb *cb_snapshot;
  linux_cb *cb_contains;
} mbt_gtk_widget_vfuncs_t;

typedef struct {
  linux_cb *cb_set_current_value;
} mbt_gtk_acc_range_vfuncs_t;

typedef struct {
  linux_cb *cb_snapshot;
  linux_cb *cb_get_current_image;
  linux_cb *cb_get_flags;
  linux_cb *cb_get_intrinsic_width;
  linux_cb *cb_get_intrinsic_height;
  linux_cb *cb_get_intrinsic_aspect_ratio;
} mbt_gdk_paintable_vfuncs_t;

static uint32_t mbt_gtk_vf_quark(void) {
  static uint32_t q = 0;
  if (q == 0) {
    q = g_quark_from_static_string("mbt-gtk-widget-vfuncs");
  }
  return q;
}

static uint32_t mbt_gtk_acc_quark(void) {
  static uint32_t q = 0;
  if (q == 0) {
    q = g_quark_from_static_string("mbt-gtk-acc-range-vfuncs");
  }
  return q;
}

static uint32_t mbt_gdk_paint_quark(void) {
  static uint32_t q = 0;
  if (q == 0) {
    q = g_quark_from_static_string("mbt-gdk-paintable-vfuncs");
  }
  return q;
}

static void *find_type_qdata(void *inst, uint32_t q) {
  if (inst == NULL || q == 0) {
    return NULL;
  }
  void *klass = *(void **)inst;
  if (klass == NULL) {
    return NULL;
  }
  size_t gt = *(size_t *)klass;
  while (gt != 0) {
    void *d = g_type_get_qdata(gt, q);
    if (d != NULL) {
      return d;
    }
    gt = g_type_parent(gt);
  }
  return NULL;
}

static mbt_gtk_widget_vfuncs_t *get_or_alloc_vfuncs(void *klass) {
  size_t gt = *(size_t *)klass;
  uint32_t q = mbt_gtk_vf_quark();
  mbt_gtk_widget_vfuncs_t *vf =
      (mbt_gtk_widget_vfuncs_t *)g_type_get_qdata(gt, q);
  if (vf == NULL) {
    vf = (mbt_gtk_widget_vfuncs_t *)calloc(1, sizeof(mbt_gtk_widget_vfuncs_t));
    g_type_set_qdata(gt, q, vf);
  }
  return vf;
}

typedef void (*mbt_vf_void_fn)(void *w);
typedef void (*mbt_vf_alloc_fn)(void *w, int w_px, int h_px, int baseline);
typedef void (*mbt_vf_measure_fn)(void *w, int orient, int for_size, int *min,
                                  int *nat, int *min_b, int *nat_b);
typedef int (*mbt_vf_focus_fn)(void *w, int dir);
typedef void (*mbt_vf_snap_fn)(void *w, void *snap);
typedef int (*mbt_vf_contains_fn)(void *w, double x, double y);

#define VF_SLOT(klass, off, fn_ty) (*(fn_ty *)((char *)(klass) + (off)))

enum {
  MBT_VF_MAP = 0,
  MBT_VF_UNMAP = 1,
  MBT_VF_REALIZE = 2,
  MBT_VF_UNREALIZE = 3,
  MBT_VF_SIZE_ALLOCATE = 4,
  MBT_VF_MEASURE = 5,
  MBT_VF_FOCUS = 6,
  MBT_VF_SNAPSHOT = 7,
  MBT_VF_CONTAINS = 8
};

#define MBT_GTK_VF_STACK_MAX 64

typedef struct {
  void *inst;
  size_t active_gtype;
  int32_t kind;
} mbt_gtk_vf_frame_t;

static _Thread_local mbt_gtk_vf_frame_t mbt_gtk_vf_stack[MBT_GTK_VF_STACK_MAX];
static _Thread_local int32_t mbt_gtk_vf_depth = 0;

size_t gtk_widget_get_type(void);

static size_t mbt_gtk_vf_start_gtype(void *inst, int32_t kind) {
  if (mbt_gtk_vf_depth > 0) {
    const mbt_gtk_vf_frame_t *top = &mbt_gtk_vf_stack[mbt_gtk_vf_depth - 1];
    if (top->inst == inst && top->kind == kind) {
      return g_type_parent(top->active_gtype);
    }
  }
  void *klass = *(void **)inst;
  return klass != NULL ? *(size_t *)klass : 0;
}

static mbt_gtk_widget_vfuncs_t *find_widget_vfunc(void *inst, int32_t kind,
                                                  size_t *out_gt) {
  if (inst == NULL) {
    return NULL;
  }
  uint32_t q = mbt_gtk_vf_quark();
  if (q == 0) {
    return NULL;
  }
  size_t widget_gt = gtk_widget_get_type();
  size_t gt = mbt_gtk_vf_start_gtype(inst, kind);
  uint32_t bit = 1u << (unsigned)kind;
  while (gt != 0) {
    mbt_gtk_widget_vfuncs_t *vf =
        (mbt_gtk_widget_vfuncs_t *)g_type_get_qdata(gt, q);
    if (vf != NULL && (vf->installed_mask & bit) != 0) {
      if (out_gt != NULL) {
        *out_gt = gt;
      }
      return vf;
    }
    if (gt == widget_gt) {
      break;
    }
    gt = g_type_parent(gt);
  }
  return NULL;
}

static inline int mbt_gtk_vf_push(void *inst, size_t gt, int32_t kind) {
  if (gt == 0 || mbt_gtk_vf_depth >= MBT_GTK_VF_STACK_MAX) {
    return 0;
  }
  mbt_gtk_vf_stack[mbt_gtk_vf_depth].inst = inst;
  mbt_gtk_vf_stack[mbt_gtk_vf_depth].active_gtype = gt;
  mbt_gtk_vf_stack[mbt_gtk_vf_depth].kind = kind;
  mbt_gtk_vf_depth++;
  return 1;
}

static inline void mbt_gtk_vf_pop(int pushed) {
  if (pushed && mbt_gtk_vf_depth > 0) {
    mbt_gtk_vf_depth--;
  }
}

static void mbt_gtk_vf_map(void *w) {
  size_t active_gt = 0;
  mbt_gtk_widget_vfuncs_t *vf = find_widget_vfunc(w, MBT_VF_MAP, &active_gt);
  if (vf != NULL && vf->orig_map != NULL) {
    int pushed = mbt_gtk_vf_push(w, active_gt, MBT_VF_MAP);
    if (pushed || vf->orig_map != mbt_gtk_vf_map) {
      vf->orig_map(w);
    }
    mbt_gtk_vf_pop(pushed);
  }
  if (vf != NULL && vf->cb_map != NULL) {
    LINUX_GIL_HOLD_SCOPE;
    void *closure = vf->cb_map->closure;
    void *invoke = vf->cb_map->invoke;
    if (closure != NULL && invoke != NULL) {
      void *obj = linux_wrap_gobject_nosink(w);
      moonbit_incref(closure);
      ((void (*)(void *, void *))invoke)(closure, obj);
      moonbit_decref(closure);
    }
  }
}

static void mbt_gtk_vf_unmap(void *w) {
  size_t active_gt = 0;
  mbt_gtk_widget_vfuncs_t *vf = find_widget_vfunc(w, MBT_VF_UNMAP, &active_gt);
  if (vf != NULL && vf->cb_unmap != NULL) {
    LINUX_GIL_HOLD_SCOPE;
    void *closure = vf->cb_unmap->closure;
    void *invoke = vf->cb_unmap->invoke;
    if (closure != NULL && invoke != NULL) {
      void *obj = linux_wrap_gobject_nosink(w);
      moonbit_incref(closure);
      ((void (*)(void *, void *))invoke)(closure, obj);
      moonbit_decref(closure);
    }
  }
  if (vf != NULL && vf->orig_unmap != NULL) {
    int pushed = mbt_gtk_vf_push(w, active_gt, MBT_VF_UNMAP);
    if (pushed || vf->orig_unmap != mbt_gtk_vf_unmap) {
      vf->orig_unmap(w);
    }
    mbt_gtk_vf_pop(pushed);
  }
}

static void mbt_gtk_vf_realize(void *w) {
  size_t active_gt = 0;
  mbt_gtk_widget_vfuncs_t *vf =
      find_widget_vfunc(w, MBT_VF_REALIZE, &active_gt);
  if (vf != NULL && vf->orig_realize != NULL) {
    int pushed = mbt_gtk_vf_push(w, active_gt, MBT_VF_REALIZE);
    if (pushed || vf->orig_realize != mbt_gtk_vf_realize) {
      vf->orig_realize(w);
    }
    mbt_gtk_vf_pop(pushed);
  }
  if (vf != NULL && vf->cb_realize != NULL) {
    LINUX_GIL_HOLD_SCOPE;
    void *closure = vf->cb_realize->closure;
    void *invoke = vf->cb_realize->invoke;
    if (closure != NULL && invoke != NULL) {
      void *obj = linux_wrap_gobject_nosink(w);
      moonbit_incref(closure);
      ((void (*)(void *, void *))invoke)(closure, obj);
      moonbit_decref(closure);
    }
  }
}

static void mbt_gtk_vf_unrealize(void *w) {
  size_t active_gt = 0;
  mbt_gtk_widget_vfuncs_t *vf =
      find_widget_vfunc(w, MBT_VF_UNREALIZE, &active_gt);
  if (vf != NULL && vf->cb_unrealize != NULL) {
    LINUX_GIL_HOLD_SCOPE;
    void *closure = vf->cb_unrealize->closure;
    void *invoke = vf->cb_unrealize->invoke;
    if (closure != NULL && invoke != NULL) {
      void *obj = linux_wrap_gobject_nosink(w);
      moonbit_incref(closure);
      ((void (*)(void *, void *))invoke)(closure, obj);
      moonbit_decref(closure);
    }
  }
  if (vf != NULL && vf->orig_unrealize != NULL) {
    int pushed = mbt_gtk_vf_push(w, active_gt, MBT_VF_UNREALIZE);
    if (pushed || vf->orig_unrealize != mbt_gtk_vf_unrealize) {
      vf->orig_unrealize(w);
    }
    mbt_gtk_vf_pop(pushed);
  }
}

static void mbt_gtk_vf_size_allocate(void *w, int width, int height,
                                     int baseline) {
  size_t active_gt = 0;
  mbt_gtk_widget_vfuncs_t *vf =
      find_widget_vfunc(w, MBT_VF_SIZE_ALLOCATE, &active_gt);
  if (vf != NULL && vf->cb_size_allocate != NULL &&
      vf->cb_size_allocate->closure != NULL) {
    LINUX_GIL_HOLD_SCOPE;
    void *closure = vf->cb_size_allocate->closure;
    void *invoke = vf->cb_size_allocate->invoke;
    if (closure != NULL && invoke != NULL) {
      void *obj = linux_wrap_gobject_nosink(w);
      moonbit_incref(closure);
      ((void (*)(void *, void *, int32_t, int32_t, int32_t))invoke)(
          closure, obj, (int32_t)width, (int32_t)height, (int32_t)baseline);
      moonbit_decref(closure);
    }
  } else if (vf != NULL && vf->orig_size_allocate != NULL) {
    int pushed = mbt_gtk_vf_push(w, active_gt, MBT_VF_SIZE_ALLOCATE);
    if (pushed || vf->orig_size_allocate != mbt_gtk_vf_size_allocate) {
      vf->orig_size_allocate(w, width, height, baseline);
    }
    mbt_gtk_vf_pop(pushed);
  }
}

MOONBIT_FFI_EXPORT void mbt_gtk_measure_write(uint64_t out4_addr,
                                                int32_t min_v, int32_t nat_v,
                                                int32_t min_b, int32_t nat_b) {
  int32_t *out4 = (int32_t *)(uintptr_t)out4_addr;
  if (out4 != NULL) {
    out4[0] = min_v;
    out4[1] = nat_v;
    out4[2] = min_b;
    out4[3] = nat_b;
  }
}

static void mbt_gtk_vf_measure(void *w, int orient, int for_size, int *min_out,
                               int *nat_out, int *min_b_out, int *nat_b_out) {
  size_t active_gt = 0;
  mbt_gtk_widget_vfuncs_t *vf =
      find_widget_vfunc(w, MBT_VF_MEASURE, &active_gt);
  if (vf != NULL && vf->cb_measure != NULL &&
      vf->cb_measure->closure != NULL) {
    LINUX_GIL_HOLD_SCOPE;
    void *closure = vf->cb_measure->closure;
    void *invoke = vf->cb_measure->invoke;
    if (closure != NULL && invoke != NULL) {
      int32_t out4[4] = {0, 0, -1, -1};
      void *obj = linux_wrap_gobject_nosink(w);
      moonbit_incref(closure);
      ((void (*)(void *, void *, int32_t, int32_t, uint64_t))invoke)(
          closure, obj, (int32_t)orient, (int32_t)for_size,
          (uint64_t)(uintptr_t)out4);
      moonbit_decref(closure);
      if (min_out != NULL) *min_out = (int)out4[0];
      if (nat_out != NULL) *nat_out = (int)out4[1];
      if (min_b_out != NULL) *min_b_out = (int)out4[2];
      if (nat_b_out != NULL) *nat_b_out = (int)out4[3];
    }
  } else if (vf != NULL && vf->orig_measure != NULL) {
    int pushed = mbt_gtk_vf_push(w, active_gt, MBT_VF_MEASURE);
    if (pushed || vf->orig_measure != mbt_gtk_vf_measure) {
      vf->orig_measure(w, orient, for_size, min_out, nat_out, min_b_out,
                       nat_b_out);
    }
    mbt_gtk_vf_pop(pushed);
  }
}

static int mbt_gtk_vf_focus(void *w, int dir) {
  size_t active_gt = 0;
  mbt_gtk_widget_vfuncs_t *vf = find_widget_vfunc(w, MBT_VF_FOCUS, &active_gt);
  if (vf != NULL && vf->cb_focus != NULL && vf->cb_focus->closure != NULL) {
    LINUX_GIL_HOLD_SCOPE;
    void *closure = vf->cb_focus->closure;
    void *invoke = vf->cb_focus->invoke;
    if (closure != NULL && invoke != NULL) {
      void *obj = linux_wrap_gobject_nosink(w);
      moonbit_incref(closure);
      int32_t r = ((int32_t(*)(void *, void *, int32_t))invoke)(
          closure, obj, (int32_t)dir);
      moonbit_decref(closure);
      return r ? 1 : 0;
    }
    return 0;
  }
  if (vf != NULL && vf->orig_focus != NULL) {
    int pushed = mbt_gtk_vf_push(w, active_gt, MBT_VF_FOCUS);
    int r = (pushed || vf->orig_focus != mbt_gtk_vf_focus)
                ? vf->orig_focus(w, dir)
                : 0;
    mbt_gtk_vf_pop(pushed);
    return r;
  }
  return 0;
}

static void mbt_gtk_vf_snapshot(void *w, void *snap) {
  size_t active_gt = 0;
  mbt_gtk_widget_vfuncs_t *vf =
      find_widget_vfunc(w, MBT_VF_SNAPSHOT, &active_gt);
  if (vf != NULL && vf->cb_snapshot != NULL &&
      vf->cb_snapshot->closure != NULL) {
    LINUX_GIL_HOLD_SCOPE;
    void *closure = vf->cb_snapshot->closure;
    void *invoke = vf->cb_snapshot->invoke;
    if (closure != NULL && invoke != NULL) {
      void *obj = linux_wrap_gobject_nosink(w);
      void *wsnap = linux_wrap_gobject_nosink(snap);
      moonbit_incref(closure);
      ((void (*)(void *, void *, void *))invoke)(closure, obj, wsnap);
      moonbit_decref(closure);
    }
  } else if (vf != NULL && vf->orig_snapshot != NULL) {
    int pushed = mbt_gtk_vf_push(w, active_gt, MBT_VF_SNAPSHOT);
    if (pushed || vf->orig_snapshot != mbt_gtk_vf_snapshot) {
      vf->orig_snapshot(w, snap);
    }
    mbt_gtk_vf_pop(pushed);
  }
}

static int mbt_gtk_vf_contains(void *w, double x, double y) {
  size_t active_gt = 0;
  mbt_gtk_widget_vfuncs_t *vf =
      find_widget_vfunc(w, MBT_VF_CONTAINS, &active_gt);
  if (vf != NULL && vf->cb_contains != NULL &&
      vf->cb_contains->closure != NULL) {
    LINUX_GIL_HOLD_SCOPE;
    void *closure = vf->cb_contains->closure;
    void *invoke = vf->cb_contains->invoke;
    if (closure != NULL && invoke != NULL) {
      void *obj = linux_wrap_gobject_nosink(w);
      moonbit_incref(closure);
      int32_t r = ((int32_t(*)(void *, void *, double, double))invoke)(
          closure, obj, x, y);
      moonbit_decref(closure);
      return r ? 1 : 0;
    }
    return 0;
  }
  if (vf != NULL && vf->orig_contains != NULL) {
    int pushed = mbt_gtk_vf_push(w, active_gt, MBT_VF_CONTAINS);
    int r = (pushed || vf->orig_contains != mbt_gtk_vf_contains)
                ? vf->orig_contains(w, x, y)
                : 0;
    mbt_gtk_vf_pop(pushed);
    return r;
  }
  return 0;
}

#define INSTALL_VF_SLOT(slot_off, fn_ty, orig_field, cb_field, tramp, bit_idx) \
  do {                                                                         \
    if (vf->cb_field != NULL) {                                                \
      linux_cb_destroy_notify(vf->cb_field);                                   \
    }                                                                          \
    fn_ty cur_ = VF_SLOT(klass, (slot_off), fn_ty);                            \
    if (cur_ != (tramp)) {                                                     \
      vf->orig_field = cur_;                                                   \
    } else if (!(vf->installed_mask & (1u << (bit_idx)))) {                    \
      vf->orig_field = cur_;                                                   \
    }                                                                          \
    vf->cb_field = cb;                                                         \
    vf->installed_mask |= (1u << (bit_idx));                                   \
    VF_SLOT(klass, (slot_off), fn_ty) = (tramp);                               \
  } while (0)

MOONBIT_FFI_EXPORT void mbt_gtk_widget_class_install_vfunc(
    uint64_t klass_addr, int32_t kind, void *invoke, void *closure) {
  void *klass = (void *)(uintptr_t)klass_addr;
  if (klass == NULL || invoke == NULL || closure == NULL) {
    return;
  }
  mbt_gtk_widget_vfuncs_t *vf = get_or_alloc_vfuncs(klass);
  linux_cb *cb = linux_cb_new(invoke, closure);
  switch (kind) {
    case MBT_VF_MAP: /* map @ 152 */
      INSTALL_VF_SLOT(152, mbt_vf_void_fn, orig_map, cb_map, mbt_gtk_vf_map,
                      MBT_VF_MAP);
      break;
    case MBT_VF_UNMAP: /* unmap @ 160 */
      INSTALL_VF_SLOT(160, mbt_vf_void_fn, orig_unmap, cb_unmap,
                      mbt_gtk_vf_unmap, MBT_VF_UNMAP);
      break;
    case MBT_VF_REALIZE: /* realize @ 168 */
      INSTALL_VF_SLOT(168, mbt_vf_void_fn, orig_realize, cb_realize,
                      mbt_gtk_vf_realize, MBT_VF_REALIZE);
      break;
    case MBT_VF_UNREALIZE: /* unrealize @ 176 */
      INSTALL_VF_SLOT(176, mbt_vf_void_fn, orig_unrealize, cb_unrealize,
                      mbt_gtk_vf_unrealize, MBT_VF_UNREALIZE);
      break;
    case MBT_VF_SIZE_ALLOCATE: /* size_allocate @ 200 */
      INSTALL_VF_SLOT(200, mbt_vf_alloc_fn, orig_size_allocate,
                      cb_size_allocate, mbt_gtk_vf_size_allocate,
                      MBT_VF_SIZE_ALLOCATE);
      break;
    case MBT_VF_MEASURE: /* measure @ 232 */
      INSTALL_VF_SLOT(232, mbt_vf_measure_fn, orig_measure, cb_measure,
                      mbt_gtk_vf_measure, MBT_VF_MEASURE);
      break;
    case MBT_VF_FOCUS: /* focus @ 256 */
      INSTALL_VF_SLOT(256, mbt_vf_focus_fn, orig_focus, cb_focus,
                      mbt_gtk_vf_focus, MBT_VF_FOCUS);
      break;
    case MBT_VF_SNAPSHOT: /* snapshot @ 320 */
      INSTALL_VF_SLOT(320, mbt_vf_snap_fn, orig_snapshot, cb_snapshot,
                      mbt_gtk_vf_snapshot, MBT_VF_SNAPSHOT);
      break;
    case MBT_VF_CONTAINS: /* contains @ 328 */
      INSTALL_VF_SLOT(328, mbt_vf_contains_fn, orig_contains, cb_contains,
                      mbt_gtk_vf_contains, MBT_VF_CONTAINS);
      break;
    default:
      linux_cb_destroy_notify(cb);
      break;
  }
}

#undef INSTALL_VF_SLOT

MOONBIT_FFI_EXPORT void mbt_gtk_widget_class_install_void(uint64_t klass_addr,
                                                          int32_t kind,
                                                          void *invoke,
                                                          void *closure) {
  mbt_gtk_widget_class_install_vfunc(klass_addr, kind, invoke, closure);
}

MOONBIT_FFI_EXPORT void mbt_gtk_widget_class_install_size_allocate(
    uint64_t klass_addr, int32_t kind, void *invoke, void *closure) {
  mbt_gtk_widget_class_install_vfunc(klass_addr, kind, invoke, closure);
}

MOONBIT_FFI_EXPORT void mbt_gtk_widget_class_install_measure(
    uint64_t klass_addr, int32_t kind, void *invoke, void *closure) {
  mbt_gtk_widget_class_install_vfunc(klass_addr, kind, invoke, closure);
}

MOONBIT_FFI_EXPORT void mbt_gtk_widget_class_install_focus(uint64_t klass_addr,
                                                           int32_t kind,
                                                           void *invoke,
                                                           void *closure) {
  mbt_gtk_widget_class_install_vfunc(klass_addr, kind, invoke, closure);
}

MOONBIT_FFI_EXPORT void mbt_gtk_widget_class_install_snapshot(
    uint64_t klass_addr, int32_t kind, void *invoke, void *closure) {
  mbt_gtk_widget_class_install_vfunc(klass_addr, kind, invoke, closure);
}

MOONBIT_FFI_EXPORT void mbt_gtk_widget_class_install_contains(
    uint64_t klass_addr, int32_t kind, void *invoke, void *closure) {
  mbt_gtk_widget_class_install_vfunc(klass_addr, kind, invoke, closure);
}

static int mbt_gtk_acc_range_set_value(void *self, double val) {
  mbt_gtk_acc_range_vfuncs_t *vf =
      (mbt_gtk_acc_range_vfuncs_t *)find_type_qdata(self, mbt_gtk_acc_quark());
  if (vf != NULL && vf->cb_set_current_value != NULL) {
    LINUX_GIL_HOLD_SCOPE;
    void *closure = vf->cb_set_current_value->closure;
    void *invoke = vf->cb_set_current_value->invoke;
    if (closure != NULL && invoke != NULL) {
      void *obj = linux_wrap_gobject_nosink(self);
      moonbit_incref(closure);
      int32_t r = ((int32_t(*)(void *, void *, double))invoke)(closure, obj, val);
      moonbit_decref(closure);
      return r ? 1 : 0;
    }
  }
  return 0;
}

MOONBIT_FFI_EXPORT void mbt_gtk_accessible_range_iface_install(
    uint64_t iface_addr, void *invoke, void *closure) {
  void *iface = (void *)(uintptr_t)iface_addr;
  if (iface == NULL || invoke == NULL || closure == NULL) {
    return;
  }
  size_t inst_gt = ((const size_t *)iface)[1];
  uint32_t q = mbt_gtk_acc_quark();
  mbt_gtk_acc_range_vfuncs_t *vf =
      (mbt_gtk_acc_range_vfuncs_t *)g_type_get_qdata(inst_gt, q);
  if (vf == NULL) {
    vf = (mbt_gtk_acc_range_vfuncs_t *)calloc(
        1, sizeof(mbt_gtk_acc_range_vfuncs_t));
    g_type_set_qdata(inst_gt, q, vf);
  }
  if (vf->cb_set_current_value != NULL) {
    linux_cb_destroy_notify(vf->cb_set_current_value);
  }
  vf->cb_set_current_value = linux_cb_new(invoke, closure);
  *(int (**)(void *, double))((char *)iface + 16) = mbt_gtk_acc_range_set_value;
}

static void mbt_gdk_paint_snapshot(void *p, void *snap, double w, double h) {
  mbt_gdk_paintable_vfuncs_t *vf =
      (mbt_gdk_paintable_vfuncs_t *)find_type_qdata(p, mbt_gdk_paint_quark());
  if (vf != NULL && vf->cb_snapshot != NULL) {
    LINUX_GIL_HOLD_SCOPE;
    void *closure = vf->cb_snapshot->closure;
    void *invoke = vf->cb_snapshot->invoke;
    if (closure != NULL && invoke != NULL) {
      void *wp = linux_wrap_gobject_nosink(p);
      void *ws = linux_wrap_gobject_nosink(snap);
      moonbit_incref(closure);
      ((void (*)(void *, void *, void *, double, double))invoke)(
          closure, wp, ws, w, h);
      moonbit_decref(closure);
    }
  }
}

static void *mbt_gdk_paint_get_current_image(void *p) {
  mbt_gdk_paintable_vfuncs_t *vf =
      (mbt_gdk_paintable_vfuncs_t *)find_type_qdata(p, mbt_gdk_paint_quark());
  if (vf != NULL && vf->cb_get_current_image != NULL) {
    LINUX_GIL_HOLD_SCOPE;
    void *closure = vf->cb_get_current_image->closure;
    void *invoke = vf->cb_get_current_image->invoke;
    if (closure != NULL && invoke != NULL) {
      void *wp = linux_wrap_gobject_nosink(p);
      moonbit_incref(closure);
      void *rw = ((void *(*)(void *, void *))invoke)(closure, wp);
      moonbit_decref(closure);
      void *raw = linux_unwrap_gobject(rw);
      void *out = raw != NULL ? g_object_ref(raw) : g_object_ref(p);
      if (rw != NULL) {
        moonbit_decref(rw);
      }
      return out;
    }
  }
  return g_object_ref(p);
}

static unsigned mbt_gdk_paint_get_flags(void *p) {
  mbt_gdk_paintable_vfuncs_t *vf =
      (mbt_gdk_paintable_vfuncs_t *)find_type_qdata(p, mbt_gdk_paint_quark());
  if (vf != NULL && vf->cb_get_flags != NULL) {
    LINUX_GIL_HOLD_SCOPE;
    void *closure = vf->cb_get_flags->closure;
    void *invoke = vf->cb_get_flags->invoke;
    if (closure != NULL && invoke != NULL) {
      void *wp = linux_wrap_gobject_nosink(p);
      moonbit_incref(closure);
      uint32_t r = ((uint32_t(*)(void *, void *))invoke)(closure, wp);
      moonbit_decref(closure);
      return (unsigned)r;
    }
  }
  return 0;
}

static int mbt_gdk_paint_get_intrinsic_width(void *p) {
  mbt_gdk_paintable_vfuncs_t *vf =
      (mbt_gdk_paintable_vfuncs_t *)find_type_qdata(p, mbt_gdk_paint_quark());
  if (vf != NULL && vf->cb_get_intrinsic_width != NULL) {
    LINUX_GIL_HOLD_SCOPE;
    void *closure = vf->cb_get_intrinsic_width->closure;
    void *invoke = vf->cb_get_intrinsic_width->invoke;
    if (closure != NULL && invoke != NULL) {
      void *wp = linux_wrap_gobject_nosink(p);
      moonbit_incref(closure);
      int32_t r = ((int32_t(*)(void *, void *))invoke)(closure, wp);
      moonbit_decref(closure);
      return (int)r;
    }
  }
  return 0;
}

static int mbt_gdk_paint_get_intrinsic_height(void *p) {
  mbt_gdk_paintable_vfuncs_t *vf =
      (mbt_gdk_paintable_vfuncs_t *)find_type_qdata(p, mbt_gdk_paint_quark());
  if (vf != NULL && vf->cb_get_intrinsic_height != NULL) {
    LINUX_GIL_HOLD_SCOPE;
    void *closure = vf->cb_get_intrinsic_height->closure;
    void *invoke = vf->cb_get_intrinsic_height->invoke;
    if (closure != NULL && invoke != NULL) {
      void *wp = linux_wrap_gobject_nosink(p);
      moonbit_incref(closure);
      int32_t r = ((int32_t(*)(void *, void *))invoke)(closure, wp);
      moonbit_decref(closure);
      return (int)r;
    }
  }
  return 0;
}

static double mbt_gdk_paint_get_intrinsic_aspect_ratio(void *p) {
  mbt_gdk_paintable_vfuncs_t *vf =
      (mbt_gdk_paintable_vfuncs_t *)find_type_qdata(p, mbt_gdk_paint_quark());
  if (vf != NULL && vf->cb_get_intrinsic_aspect_ratio != NULL) {
    LINUX_GIL_HOLD_SCOPE;
    void *closure = vf->cb_get_intrinsic_aspect_ratio->closure;
    void *invoke = vf->cb_get_intrinsic_aspect_ratio->invoke;
    if (closure != NULL && invoke != NULL) {
      void *wp = linux_wrap_gobject_nosink(p);
      moonbit_incref(closure);
      double r = ((double (*)(void *, void *))invoke)(closure, wp);
      moonbit_decref(closure);
      return r;
    }
  }
  return 0.0;
}

MOONBIT_FFI_EXPORT void mbt_gdk_paintable_iface_install(uint64_t iface_addr,
                                                        int32_t slot,
                                                        void *invoke,
                                                        void *closure) {
  void *iface = (void *)(uintptr_t)iface_addr;
  if (iface == NULL || invoke == NULL || closure == NULL) {
    return;
  }
  size_t inst_gt = ((const size_t *)iface)[1];
  uint32_t q = mbt_gdk_paint_quark();
  mbt_gdk_paintable_vfuncs_t *vf =
      (mbt_gdk_paintable_vfuncs_t *)g_type_get_qdata(inst_gt, q);
  if (vf == NULL) {
    vf = (mbt_gdk_paintable_vfuncs_t *)calloc(
        1, sizeof(mbt_gdk_paintable_vfuncs_t));
    g_type_set_qdata(inst_gt, q, vf);
  }
  linux_cb *cb = linux_cb_new(invoke, closure);
  switch (slot) {
    case 0:
      if (vf->cb_snapshot != NULL) {
        linux_cb_destroy_notify(vf->cb_snapshot);
      }
      vf->cb_snapshot = cb;
      *(void (**)(void *, void *, double, double))((char *)iface + 16) =
          mbt_gdk_paint_snapshot;
      break;
    case 1:
      if (vf->cb_get_current_image != NULL) {
        linux_cb_destroy_notify(vf->cb_get_current_image);
      }
      vf->cb_get_current_image = cb;
      *(void *(**)(void *))((char *)iface + 24) =
          mbt_gdk_paint_get_current_image;
      break;
    case 2:
      if (vf->cb_get_flags != NULL) {
        linux_cb_destroy_notify(vf->cb_get_flags);
      }
      vf->cb_get_flags = cb;
      *(unsigned (**)(void *))((char *)iface + 32) = mbt_gdk_paint_get_flags;
      break;
    case 3:
      if (vf->cb_get_intrinsic_width != NULL) {
        linux_cb_destroy_notify(vf->cb_get_intrinsic_width);
      }
      vf->cb_get_intrinsic_width = cb;
      *(int (**)(void *))((char *)iface + 40) =
          mbt_gdk_paint_get_intrinsic_width;
      break;
    case 4:
      if (vf->cb_get_intrinsic_height != NULL) {
        linux_cb_destroy_notify(vf->cb_get_intrinsic_height);
      }
      vf->cb_get_intrinsic_height = cb;
      *(int (**)(void *))((char *)iface + 48) =
          mbt_gdk_paint_get_intrinsic_height;
      break;
    case 5:
      if (vf->cb_get_intrinsic_aspect_ratio != NULL) {
        linux_cb_destroy_notify(vf->cb_get_intrinsic_aspect_ratio);
      }
      vf->cb_get_intrinsic_aspect_ratio = cb;
      *(double (**)(void *))((char *)iface + 56) =
          mbt_gdk_paint_get_intrinsic_aspect_ratio;
      break;
    default:
      linux_cb_destroy_notify(cb);
      break;
  }
}

MOONBIT_FFI_EXPORT void mbt_gdk_paintable_install_snapshot(uint64_t iface_addr,
                                                           int32_t slot,
                                                           void *invoke,
                                                           void *closure) {
  mbt_gdk_paintable_iface_install(iface_addr, slot, invoke, closure);
}

MOONBIT_FFI_EXPORT void mbt_gdk_paintable_install_current_image(
    uint64_t iface_addr, int32_t slot, void *invoke, void *closure) {
  mbt_gdk_paintable_iface_install(iface_addr, slot, invoke, closure);
}

MOONBIT_FFI_EXPORT void mbt_gdk_paintable_install_flags(uint64_t iface_addr,
                                                        int32_t slot,
                                                        void *invoke,
                                                        void *closure) {
  mbt_gdk_paintable_iface_install(iface_addr, slot, invoke, closure);
}

MOONBIT_FFI_EXPORT void mbt_gdk_paintable_install_i32(uint64_t iface_addr,
                                                      int32_t slot,
                                                      void *invoke,
                                                      void *closure) {
  mbt_gdk_paintable_iface_install(iface_addr, slot, invoke, closure);
}

MOONBIT_FFI_EXPORT void mbt_gdk_paintable_install_f64(uint64_t iface_addr,
                                                      int32_t slot,
                                                      void *invoke,
                                                      void *closure) {
  mbt_gdk_paintable_iface_install(iface_addr, slot, invoke, closure);
}

MOONBIT_FFI_EXPORT void mbt_gtk_accessible_update_values(
    void *acc_h, int32_t kind, int32_t *keys, void *vals_arr, int32_t count) {
  void *acc = linux_unwrap_gobject(acc_h);
  if (acc == NULL || count <= 0 || keys == NULL || vals_arr == NULL) {
    return;
  }
  int32_t keys_n = Moonbit_array_length(keys);
  int32_t vals_n = Moonbit_array_length(vals_arr);
  if (count > keys_n) {
    count = keys_n;
  }
  if (count > vals_n) {
    count = vals_n;
  }
  if (count <= 0) {
    return;
  }
  int32_t *ckeys = (int32_t *)malloc((size_t)count * sizeof(int32_t));
  /* GValue sizeof=24 */
  unsigned char *gvals = (unsigned char *)calloc((size_t)count, 24);
  if (ckeys == NULL || gvals == NULL) {
    free(ckeys);
    free(gvals);
    return;
  }
  memcpy(ckeys, keys, (size_t)count * sizeof(int32_t));
  void **box_handles = (void **)vals_arr;
  for (int32_t i = 0; i < count; i++) {
    const void *gv = linux_unwrap_boxed(box_handles[i]);
    if (gv != NULL) {
      memcpy(gvals + (size_t)i * 24, gv, 24);
    }
  }
  {
    LINUX_GIL_RELEASE_SCOPE;
    if (kind == 0) {
      gtk_accessible_update_property_value(acc, count, ckeys, gvals);
    } else if (kind == 1) {
      gtk_accessible_update_state_value(acc, count, ckeys, gvals);
    } else {
      gtk_accessible_update_relation_value(acc, count, ckeys, gvals);
    }
  }
  free(ckeys);
  free(gvals);
}
