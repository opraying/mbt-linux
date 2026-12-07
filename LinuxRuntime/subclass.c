/*
 * Headerless GObject subclassing support (`g_type_register_static_simple`).
 */
#include "runtime.h"

#include <pthread.h>
#include <stdlib.h>
#include <string.h>

#define LINUX_G_TYPE_NONE ((size_t)(1 << 2))
#define LINUX_G_PARAM_READWRITE 3u
#define LINUX_G_SIGNAL_RUN_LAST 2

typedef struct {
  size_t g_type;
} linux_gtype_class_t;

typedef struct {
  linux_gtype_class_t *g_class;
} linux_gtype_instance_t;

typedef struct {
  linux_gtype_class_t g_type_class;
  void *construct_properties;
  void *(*constructor)(size_t type, unsigned n_construct_properties,
                       void *construct_properties);
  void (*set_property)(void *object, unsigned property_id, const void *value,
                       void *pspec);
  void (*get_property)(void *object, unsigned property_id, void *value,
                       void *pspec);
  void (*dispose)(void *object);
  void (*finalize)(void *object);
} linux_gobject_class_t;

typedef struct {
  size_t type;
  const char *type_name;
  unsigned class_size;
  unsigned instance_size;
} linux_gtype_query_t;

typedef struct {
  size_t g_type;
  size_t g_instance_type;
} linux_gtype_interface_t;

typedef struct {
  linux_gtype_interface_t g_iface;
  size_t (*get_item_type)(void *list);
  unsigned (*get_n_items)(void *list);
  void *(*get_item)(void *list, unsigned position);
} linux_glist_model_iface_t;

typedef struct {
  void (*interface_init)(void *g_iface, void *iface_data);
  void (*interface_finalize)(void *g_iface, void *iface_data);
  void *interface_data;
} linux_ginterface_info_t;

void *g_object_ref(void *object);
size_t g_list_model_get_type(void);
void g_list_model_items_changed(void *list, unsigned position, unsigned removed,
                                unsigned added);
void g_type_add_interface_static(size_t instance_type, size_t interface_type,
                                 const linux_ginterface_info_t *info);
void g_type_query(size_t type, linux_gtype_query_t *query);
size_t g_type_register_static_simple(
    size_t parent_type, const char *type_name, unsigned class_size,
    void (*class_init)(void *, void *), unsigned instance_size,
    void (*instance_init)(void *, void *), int flags);
size_t g_type_from_name(const char *name);
void *g_type_class_peek_parent(void *g_class);
void g_object_class_install_property(void *oclass, unsigned property_id,
                                     void *pspec);
void *g_param_spec_string(const char *name, const char *nick, const char *blurb,
                          const char *default_value, unsigned flags);
void *g_param_spec_int(const char *name, const char *nick, const char *blurb,
                       int min, int max, int default_value, unsigned flags);
void *g_param_spec_boolean(const char *name, const char *nick,
                           const char *blurb, int default_value,
                           unsigned flags);
void *g_param_spec_double(const char *name, const char *nick, const char *blurb,
                          double min, double max, double default_value,
                          unsigned flags);
void *g_param_spec_int64(const char *name, const char *nick, const char *blurb,
                         int64_t min, int64_t max, int64_t default_value,
                         unsigned flags);
void *g_param_spec_uint(const char *name, const char *nick, const char *blurb,
                        unsigned min, unsigned max, unsigned default_value,
                        unsigned flags);
void *g_param_spec_float(const char *name, const char *nick, const char *blurb,
                         float min, float max, float default_value,
                         unsigned flags);
void *g_param_spec_object(const char *name, const char *nick, const char *blurb,
                          size_t object_type, unsigned flags);
void *g_param_spec_boxed(const char *name, const char *nick, const char *blurb,
                         size_t boxed_type, unsigned flags);
void *g_param_spec_enum(const char *name, const char *nick, const char *blurb,
                        size_t enum_type, int default_value, unsigned flags);
void *g_param_spec_flags(const char *name, const char *nick, const char *blurb,
                         size_t flags_type, unsigned default_value,
                         unsigned flags);
void *g_param_spec_variant(const char *name, const char *nick, const char *blurb,
                           const void *type, void *default_value,
                           unsigned flags);
void *g_variant_ref_sink(void *value);
void g_variant_unref(void *value);
size_t g_variant_get_gtype(void);
unsigned g_signal_newv(const char *signal_name, size_t itype, int signal_flags,
                       void *class_closure, void *accumulator, void *accu_data,
                       void *c_marshaller, size_t return_type, unsigned n_params,
                       size_t *param_types);
uint32_t g_quark_from_string(const char *str);
void g_object_set_qdata_full(void *object, uint32_t quark, void *data,
                             void (*destroy)(void *));
void *g_object_get_qdata(void *object, uint32_t quark);

typedef enum {
  LINUX_PROP_STRING = 1,
  LINUX_PROP_INT = 2,
  LINUX_PROP_BOOL = 3,
  LINUX_PROP_DOUBLE = 4,
  LINUX_PROP_INT64 = 5,
  LINUX_PROP_UINT = 6,
  LINUX_PROP_FLOAT = 7,
  LINUX_PROP_OBJECT = 8,
  LINUX_PROP_BOXED = 9,
  LINUX_PROP_ENUM = 10,
  LINUX_PROP_FLAGS = 11,
  LINUX_PROP_VARIANT = 12
} linux_prop_kind_t;

typedef struct {
  int32_t kind;
  char *name;
  char *def_str;
  int32_t def_int;
  int32_t min_int;
  int32_t max_int;
  int32_t def_bool;
  double def_double;
  double min_double;
  double max_double;
  int64_t def_int64;
  int64_t min_int64;
  int64_t max_int64;
  uint32_t def_uint;
  uint32_t min_uint;
  uint32_t max_uint;
  float def_float;
  float min_float;
  float max_float;
  size_t prop_gtype;
} linux_prop_def_t;

typedef struct {
  char *name;
  size_t return_type;
  unsigned n_params;
  size_t *param_types;
} linux_signal_def_t;

typedef struct {
  size_t iface_type;
  linux_cb *init_cb;
} linux_iface_def_t;

typedef struct {
  size_t gtype;
  size_t parent_type;
  char *type_name;
  linux_prop_def_t *props;
  int32_t n_props;
  int32_t cap_props;
  linux_signal_def_t *signals;
  int32_t n_signals;
  int32_t cap_signals;
  linux_iface_def_t *ifaces;
  int32_t n_ifaces;
  int32_t cap_ifaces;
  linux_cb **class_init_hooks;
  int32_t n_class_hooks;
  int32_t cap_class_hooks;
  linux_cb *get_prop_cb; /* (obj, name, kind, ctx) -> void */
  linux_cb *set_prop_cb; /* (obj, name, kind, i64_val, f64_val, str_val, obj_val, box_val) -> void */
  linux_cb *init_cb;     /* (raw_ptr) -> void */
  linux_cb *dispose_cb;  /* (raw_ptr) -> void */
  linux_cb *finalize_cb; /* (raw_ptr) -> void */
  int has_list_model;
  size_t lm_item_type;
  linux_cb *lm_get_n_items_cb; /* (obj) -> uint32_t */
  linux_cb *lm_get_item_cb;    /* (obj, pos, out_ctx) -> void */
  void (*parent_dispose)(void *obj);
  void (*parent_finalize)(void *obj);
} linux_subclass_def_t;

static pthread_mutex_t linux_sub_mu = PTHREAD_MUTEX_INITIALIZER;
static linux_subclass_def_t **linux_sub_defs = NULL;
static int32_t linux_sub_count = 0;
static int32_t linux_sub_cap = 0;

static linux_subclass_def_t *linux_find_sub_by_gtype(size_t gt) {
  pthread_mutex_lock(&linux_sub_mu);
  linux_subclass_def_t *found = NULL;
  for (int32_t i = 0; i < linux_sub_count; i++) {
    if (linux_sub_defs[i] != NULL && linux_sub_defs[i]->gtype == gt) {
      found = linux_sub_defs[i];
      break;
    }
  }
  pthread_mutex_unlock(&linux_sub_mu);
  return found;
}

static void linux_subclass_set_property(void *object, unsigned property_id,
                                        const void *value, void *pspec) {
  (void)pspec;
  if (object == NULL || property_id == 0) {
    return;
  }
  size_t gt = ((linux_gtype_instance_t *)object)->g_class->g_type;
  linux_subclass_def_t *def = linux_find_sub_by_gtype(gt);
  if (def == NULL || (int32_t)property_id > def->n_props ||
      def->set_prop_cb == NULL) {
    return;
  }
  linux_prop_def_t *pd = &def->props[property_id - 1];
  LINUX_GIL_HOLD_SCOPE;
  void *closure = def->set_prop_cb->closure;
  void *invoke = def->set_prop_cb->invoke;
  if (closure == NULL || invoke == NULL) {
    return;
  }
  void *wobj = linux_wrap_gobject_nosink(object);
  moonbit_string_t pname = linux_utf8_to_string(pd->name, 0);
  int64_t ival = 0;
  double dval = 0.0;
  moonbit_string_t sval = NULL;
  void *oval = NULL;
  void *bval = NULL;
  if (pd->kind == LINUX_PROP_STRING) {
    const char *raw = linux_value_get_string_val(value);
    sval = raw != NULL ? linux_utf8_to_string(raw, 0) : linux_null_string();
  } else if (pd->kind == LINUX_PROP_INT) {
    ival = (int64_t)linux_value_get_int_val(value);
  } else if (pd->kind == LINUX_PROP_BOOL) {
    ival = linux_value_get_bool_val(value) ? 1 : 0;
  } else if (pd->kind == LINUX_PROP_DOUBLE) {
    dval = linux_value_get_double_val(value);
  } else if (pd->kind == LINUX_PROP_INT64) {
    ival = linux_value_get_int64_val(value);
  } else if (pd->kind == LINUX_PROP_UINT) {
    ival = (int64_t)(uint64_t)linux_value_get_uint_val(value);
  } else if (pd->kind == LINUX_PROP_FLOAT) {
    dval = (double)linux_value_get_float_val(value);
  } else if (pd->kind == LINUX_PROP_OBJECT) {
    void *ro = linux_value_get_object_val(value);
    if (ro != NULL) {
      oval = linux_wrap_gobject_nosink(ro);
    }
  } else if (pd->kind == LINUX_PROP_BOXED) {
    void *rb = linux_value_get_boxed_val(value);
    if (rb != NULL) {
      bval = linux_wrap_boxed(rb, pd->prop_gtype, NULL, NULL, 0);
    }
  } else if (pd->kind == LINUX_PROP_ENUM) {
    ival = (int64_t)linux_value_get_enum_val(value);
  } else if (pd->kind == LINUX_PROP_FLAGS) {
    ival = (int64_t)(uint64_t)linux_value_get_flags_val(value);
  } else if (pd->kind == LINUX_PROP_VARIANT) {
    void *rv = linux_value_get_variant_val(value);
    if (rv != NULL) {
      bval = linux_wrap_boxed(rv, 0, (void *)g_variant_ref_sink,
                              (void *)g_variant_unref, 0);
    }
  }
  if (sval == NULL) {
    sval = linux_null_string();
  }
  moonbit_incref(closure);
  ((void (*)(void *, void *, moonbit_string_t, int32_t, int64_t, double,
             moonbit_string_t, void *, void *))invoke)(
      closure, wobj, pname, pd->kind, ival, dval, sval, oval, bval);
  moonbit_decref(closure);
}

static void linux_subclass_get_property(void *object, unsigned property_id,
                                        void *value, void *pspec) {
  (void)pspec;
  if (object == NULL || property_id == 0) {
    return;
  }
  size_t gt = ((linux_gtype_instance_t *)object)->g_class->g_type;
  linux_subclass_def_t *def = linux_find_sub_by_gtype(gt);
  if (def == NULL || (int32_t)property_id > def->n_props ||
      def->get_prop_cb == NULL) {
    return;
  }
  linux_prop_def_t *pd = &def->props[property_id - 1];
  LINUX_GIL_HOLD_SCOPE;
  void *closure = def->get_prop_cb->closure;
  void *invoke = def->get_prop_cb->invoke;
  if (closure == NULL || invoke == NULL) {
    return;
  }
  void *wobj = linux_wrap_gobject_nosink(object);
  moonbit_string_t pname = linux_utf8_to_string(pd->name, 0);
  moonbit_incref(closure);
  ((void (*)(void *, void *, moonbit_string_t, int32_t, uint64_t))invoke)(
      closure, wobj, pname, pd->kind, (uint64_t)(uintptr_t)value);
  moonbit_decref(closure);
}

static void linux_subclass_dispose(void *object) {
  if (object == NULL) {
    return;
  }
  size_t gt = ((linux_gtype_instance_t *)object)->g_class->g_type;
  linux_subclass_def_t *def = linux_find_sub_by_gtype(gt);
  if (def != NULL && def->dispose_cb != NULL) {
    LINUX_GIL_HOLD_SCOPE;
    void *closure = def->dispose_cb->closure;
    void *invoke = def->dispose_cb->invoke;
    if (closure != NULL && invoke != NULL) {
      moonbit_incref(closure);
      ((void (*)(void *, uint64_t))invoke)(
          closure, (uint64_t)(uintptr_t)object);
      moonbit_decref(closure);
    }
  }
  linux_drain_deferred_for_object(object);
  if (def != NULL && def->parent_dispose != NULL) {
    def->parent_dispose(object);
  }
}

static void linux_subclass_finalize(void *object) {
  if (object == NULL) {
    return;
  }
  size_t gt = ((linux_gtype_instance_t *)object)->g_class->g_type;
  linux_subclass_def_t *def = linux_find_sub_by_gtype(gt);
  if (def != NULL && def->finalize_cb != NULL) {
    LINUX_GIL_HOLD_SCOPE;
    void *closure = def->finalize_cb->closure;
    void *invoke = def->finalize_cb->invoke;
    if (closure != NULL && invoke != NULL) {
      moonbit_incref(closure);
      ((void (*)(void *, uint64_t))invoke)(
          closure, (uint64_t)(uintptr_t)object);
      moonbit_decref(closure);
    }
  }
  if (def != NULL && def->parent_finalize != NULL) {
    def->parent_finalize(object);
  }
}

static size_t linux_subclass_list_get_item_type(void *list) {
  if (list == NULL) {
    return 0;
  }
  size_t gt = ((linux_gtype_instance_t *)list)->g_class->g_type;
  linux_subclass_def_t *def = linux_find_sub_by_gtype(gt);
  if (def == NULL) {
    return 0;
  }
  return def->lm_item_type;
}

static unsigned linux_subclass_list_get_n_items(void *list) {
  if (list == NULL) {
    return 0;
  }
  size_t gt = ((linux_gtype_instance_t *)list)->g_class->g_type;
  linux_subclass_def_t *def = linux_find_sub_by_gtype(gt);
  if (def == NULL || def->lm_get_n_items_cb == NULL) {
    return 0;
  }
  uint32_t n = 0;
  {
    LINUX_GIL_HOLD_SCOPE;
    void *closure = def->lm_get_n_items_cb->closure;
    void *invoke = def->lm_get_n_items_cb->invoke;
    if (closure != NULL && invoke != NULL) {
      void *wobj = linux_wrap_gobject_nosink(list);
      moonbit_incref(closure);
      n = ((uint32_t (*)(void *, void *))invoke)(closure, wobj);
      moonbit_decref(closure);
    }
  }
  return (unsigned)n;
}

static void *linux_subclass_list_get_item(void *list, unsigned position) {
  if (list == NULL) {
    return NULL;
  }
  size_t gt = ((linux_gtype_instance_t *)list)->g_class->g_type;
  linux_subclass_def_t *def = linux_find_sub_by_gtype(gt);
  if (def == NULL || def->lm_get_item_cb == NULL) {
    return NULL;
  }
  void *out_obj = NULL;
  {
    LINUX_GIL_HOLD_SCOPE;
    void *closure = def->lm_get_item_cb->closure;
    void *invoke = def->lm_get_item_cb->invoke;
    if (closure != NULL && invoke != NULL) {
      void *wobj = linux_wrap_gobject_nosink(list);
      moonbit_incref(closure);
      ((void (*)(void *, void *, uint32_t, uint64_t))invoke)(
          closure, wobj, (uint32_t)position, (uint64_t)(uintptr_t)&out_obj);
      moonbit_decref(closure);
    }
  }
  return out_obj;
}

static void linux_subclass_custom_iface_init(void *g_iface, void *iface_data) {
  linux_iface_def_t *idef = (linux_iface_def_t *)iface_data;
  if (idef == NULL || idef->init_cb == NULL || idef->init_cb->closure == NULL) {
    return;
  }
  LINUX_GIL_HOLD_SCOPE;
  void *closure = idef->init_cb->closure;
  void *invoke = idef->init_cb->invoke;
  if (closure == NULL || invoke == NULL) {
    return;
  }
  moonbit_incref(closure);
  ((void (*)(void *, uint64_t))invoke)(
      closure, (uint64_t)(uintptr_t)g_iface);
  moonbit_decref(closure);
}

static void linux_subclass_list_model_iface_init(void *g_iface,
                                                 void *iface_data) {
  (void)iface_data;
  linux_glist_model_iface_t *iface = (linux_glist_model_iface_t *)g_iface;
  iface->get_item_type = linux_subclass_list_get_item_type;
  iface->get_n_items = linux_subclass_list_get_n_items;
  iface->get_item = linux_subclass_list_get_item;
}

static void linux_subclass_class_init(void *klass, void *class_data) {
  (void)class_data;
  linux_gobject_class_t *gclass = (linux_gobject_class_t *)klass;
  size_t gt = gclass->g_type_class.g_type;
  linux_subclass_def_t *def = linux_find_sub_by_gtype(gt);
  if (def == NULL) {
    return;
  }
  linux_gobject_class_t *parent_class =
      (linux_gobject_class_t *)g_type_class_peek_parent(klass);
  if (parent_class != NULL) {
    def->parent_dispose = parent_class->dispose;
    def->parent_finalize = parent_class->finalize;
  }
  gclass->set_property = linux_subclass_set_property;
  gclass->get_property = linux_subclass_get_property;
  if (def->dispose_cb != NULL) {
    gclass->dispose = linux_subclass_dispose;
  }
  if (def->finalize_cb != NULL) {
    gclass->finalize = linux_subclass_finalize;
  }

  for (int32_t i = 0; i < def->n_props; i++) {
    linux_prop_def_t *pd = &def->props[i];
    void *pspec = NULL;
    if (pd->kind == LINUX_PROP_STRING) {
      pspec = g_param_spec_string(pd->name, pd->name, pd->name, pd->def_str,
                                  LINUX_G_PARAM_READWRITE);
    } else if (pd->kind == LINUX_PROP_INT) {
      pspec = g_param_spec_int(pd->name, pd->name, pd->name, pd->min_int,
                               pd->max_int, pd->def_int,
                               LINUX_G_PARAM_READWRITE);
    } else if (pd->kind == LINUX_PROP_BOOL) {
      pspec = g_param_spec_boolean(pd->name, pd->name, pd->name, pd->def_bool,
                                   LINUX_G_PARAM_READWRITE);
    } else if (pd->kind == LINUX_PROP_DOUBLE) {
      pspec = g_param_spec_double(pd->name, pd->name, pd->name, pd->min_double,
                                  pd->max_double, pd->def_double,
                                  LINUX_G_PARAM_READWRITE);
    } else if (pd->kind == LINUX_PROP_INT64) {
      pspec = g_param_spec_int64(pd->name, pd->name, pd->name, pd->min_int64,
                                 pd->max_int64, pd->def_int64,
                                 LINUX_G_PARAM_READWRITE);
    } else if (pd->kind == LINUX_PROP_UINT) {
      pspec = g_param_spec_uint(pd->name, pd->name, pd->name, pd->min_uint,
                                pd->max_uint, pd->def_uint,
                                LINUX_G_PARAM_READWRITE);
    } else if (pd->kind == LINUX_PROP_FLOAT) {
      pspec = g_param_spec_float(pd->name, pd->name, pd->name, pd->min_float,
                                 pd->max_float, pd->def_float,
                                 LINUX_G_PARAM_READWRITE);
    } else if (pd->kind == LINUX_PROP_OBJECT) {
      pspec = g_param_spec_object(pd->name, pd->name, pd->name, pd->prop_gtype,
                                  LINUX_G_PARAM_READWRITE);
    } else if (pd->kind == LINUX_PROP_BOXED) {
      pspec = g_param_spec_boxed(pd->name, pd->name, pd->name, pd->prop_gtype,
                                 LINUX_G_PARAM_READWRITE);
    } else if (pd->kind == LINUX_PROP_ENUM) {
      pspec = g_param_spec_enum(pd->name, pd->name, pd->name, pd->prop_gtype,
                                pd->def_int, LINUX_G_PARAM_READWRITE);
    } else if (pd->kind == LINUX_PROP_FLAGS) {
      pspec = g_param_spec_flags(pd->name, pd->name, pd->name, pd->prop_gtype,
                                 pd->def_uint, LINUX_G_PARAM_READWRITE);
    } else if (pd->kind == LINUX_PROP_VARIANT) {
      const char *vt = pd->def_str != NULL && pd->def_str[0] != '\0'
                           ? pd->def_str
                           : "*";
      pspec = g_param_spec_variant(pd->name, pd->name, pd->name, vt, NULL,
                                   LINUX_G_PARAM_READWRITE);
    }
    if (pspec != NULL) {
      g_object_class_install_property(klass, (unsigned)(i + 1), pspec);
    }
  }
  for (int32_t i = 0; i < def->n_signals; i++) {
    linux_signal_def_t *sd = &def->signals[i];
    size_t rtype = sd->return_type != 0 ? sd->return_type : LINUX_G_TYPE_NONE;
    g_signal_newv(sd->name, gt, LINUX_G_SIGNAL_RUN_LAST, NULL, NULL, NULL,
                  NULL, rtype, sd->n_params, sd->param_types);
  }
  for (int32_t i = 0; i < def->n_class_hooks; i++) {
    linux_cb *hook = def->class_init_hooks[i];
    if (hook != NULL && hook->closure != NULL) {
      LINUX_GIL_HOLD_SCOPE;
      void *closure = hook->closure;
      void *invoke = hook->invoke;
      if (closure != NULL && invoke != NULL) {
        moonbit_incref(closure);
        ((void (*)(void *, uint64_t, uint64_t))invoke)(
            closure, (uint64_t)(uintptr_t)klass,
            (uint64_t)(uintptr_t)parent_class);
        moonbit_decref(closure);
      }
    }
  }
}

static void linux_subclass_instance_init(void *instance, void *klass) {
  if (instance == NULL) {
    return;
  }
  size_t gt = klass != NULL ? ((linux_gtype_class_t *)klass)->g_type
                            : ((linux_gtype_instance_t *)instance)->g_class->g_type;
  linux_subclass_def_t *def = linux_find_sub_by_gtype(gt);
  if (def == NULL || def->init_cb == NULL) {
    return;
  }
  LINUX_GIL_HOLD_SCOPE;
  void *closure = def->init_cb->closure;
  void *invoke = def->init_cb->invoke;
  if (closure != NULL && invoke != NULL) {
    moonbit_incref(closure);
    ((void (*)(void *, uint64_t))invoke)(
        closure, (uint64_t)(uintptr_t)instance);
    moonbit_decref(closure);
  }
}

MOONBIT_FFI_EXPORT uint64_t linux_subclass_builder_new(
    moonbit_string_t name, uint64_t parent_type) {
  char *cname = linux_string_to_utf8(name);
  linux_subclass_def_t *def =
      (linux_subclass_def_t *)calloc(1, sizeof(linux_subclass_def_t));
  def->type_name = cname;
  def->parent_type = (size_t)parent_type;
  return (uint64_t)(uintptr_t)def;
}

static void linux_sub_push_prop(linux_subclass_def_t *def,
                                linux_prop_def_t prop) {
  if (def->n_props == def->cap_props) {
    int32_t nc = def->cap_props == 0 ? 8 : def->cap_props * 2;
    def->props = (linux_prop_def_t *)realloc(
        def->props, (size_t)nc * sizeof(linux_prop_def_t));
    def->cap_props = nc;
  }
  def->props[def->n_props++] = prop;
}

MOONBIT_FFI_EXPORT void linux_subclass_add_prop_string(
    uint64_t def_ptr, moonbit_string_t name, moonbit_string_t def_val) {
  linux_subclass_def_t *def = (linux_subclass_def_t *)(uintptr_t)def_ptr;
  if (def == NULL) return;
  linux_prop_def_t p;
  memset(&p, 0, sizeof(p));
  p.kind = LINUX_PROP_STRING;
  p.name = linux_string_to_utf8(name);
  p.def_str = linux_string_to_utf8(def_val);
  linux_sub_push_prop(def, p);
}

MOONBIT_FFI_EXPORT void linux_subclass_add_prop_int(
    uint64_t def_ptr, moonbit_string_t name, int32_t min_v, int32_t max_v,
    int32_t def_v) {
  linux_subclass_def_t *def = (linux_subclass_def_t *)(uintptr_t)def_ptr;
  if (def == NULL) return;
  linux_prop_def_t p;
  memset(&p, 0, sizeof(p));
  p.kind = LINUX_PROP_INT;
  p.name = linux_string_to_utf8(name);
  p.min_int = min_v;
  p.max_int = max_v;
  p.def_int = def_v;
  linux_sub_push_prop(def, p);
}

MOONBIT_FFI_EXPORT void linux_subclass_add_prop_bool(
    uint64_t def_ptr, moonbit_string_t name, int32_t def_v) {
  linux_subclass_def_t *def = (linux_subclass_def_t *)(uintptr_t)def_ptr;
  if (def == NULL) return;
  linux_prop_def_t p;
  memset(&p, 0, sizeof(p));
  p.kind = LINUX_PROP_BOOL;
  p.name = linux_string_to_utf8(name);
  p.def_bool = def_v ? 1 : 0;
  linux_sub_push_prop(def, p);
}

MOONBIT_FFI_EXPORT void linux_subclass_add_prop_double(
    uint64_t def_ptr, moonbit_string_t name, double min_v, double max_v,
    double def_v) {
  linux_subclass_def_t *def = (linux_subclass_def_t *)(uintptr_t)def_ptr;
  if (def == NULL) return;
  linux_prop_def_t p;
  memset(&p, 0, sizeof(p));
  p.kind = LINUX_PROP_DOUBLE;
  p.name = linux_string_to_utf8(name);
  p.min_double = min_v;
  p.max_double = max_v;
  p.def_double = def_v;
  linux_sub_push_prop(def, p);
}

MOONBIT_FFI_EXPORT void linux_subclass_add_prop_int64(
    uint64_t def_ptr, moonbit_string_t name, int64_t min_v, int64_t max_v,
    int64_t def_v) {
  linux_subclass_def_t *def = (linux_subclass_def_t *)(uintptr_t)def_ptr;
  if (def == NULL) return;
  linux_prop_def_t p;
  memset(&p, 0, sizeof(p));
  p.kind = LINUX_PROP_INT64;
  p.name = linux_string_to_utf8(name);
  p.min_int64 = min_v;
  p.max_int64 = max_v;
  p.def_int64 = def_v;
  linux_sub_push_prop(def, p);
}

MOONBIT_FFI_EXPORT void linux_subclass_add_prop_uint(
    uint64_t def_ptr, moonbit_string_t name, uint32_t min_v, uint32_t max_v,
    uint32_t def_v) {
  linux_subclass_def_t *def = (linux_subclass_def_t *)(uintptr_t)def_ptr;
  if (def == NULL) return;
  linux_prop_def_t p;
  memset(&p, 0, sizeof(p));
  p.kind = LINUX_PROP_UINT;
  p.name = linux_string_to_utf8(name);
  p.min_uint = min_v;
  p.max_uint = max_v;
  p.def_uint = def_v;
  linux_sub_push_prop(def, p);
}

MOONBIT_FFI_EXPORT void linux_subclass_add_prop_float(
    uint64_t def_ptr, moonbit_string_t name, float min_v, float max_v,
    float def_v) {
  linux_subclass_def_t *def = (linux_subclass_def_t *)(uintptr_t)def_ptr;
  if (def == NULL) return;
  linux_prop_def_t p;
  memset(&p, 0, sizeof(p));
  p.kind = LINUX_PROP_FLOAT;
  p.name = linux_string_to_utf8(name);
  p.min_float = min_v;
  p.max_float = max_v;
  p.def_float = def_v;
  linux_sub_push_prop(def, p);
}

MOONBIT_FFI_EXPORT void linux_subclass_add_prop_object(
    uint64_t def_ptr, moonbit_string_t name, uint64_t obj_gtype) {
  linux_subclass_def_t *def = (linux_subclass_def_t *)(uintptr_t)def_ptr;
  if (def == NULL) return;
  linux_prop_def_t p;
  memset(&p, 0, sizeof(p));
  p.kind = LINUX_PROP_OBJECT;
  p.name = linux_string_to_utf8(name);
  p.prop_gtype = (size_t)obj_gtype;
  linux_sub_push_prop(def, p);
}

MOONBIT_FFI_EXPORT void linux_subclass_add_prop_boxed(
    uint64_t def_ptr, moonbit_string_t name, uint64_t boxed_gtype) {
  linux_subclass_def_t *def = (linux_subclass_def_t *)(uintptr_t)def_ptr;
  if (def == NULL) return;
  linux_prop_def_t p;
  memset(&p, 0, sizeof(p));
  p.kind = LINUX_PROP_BOXED;
  p.name = linux_string_to_utf8(name);
  p.prop_gtype = (size_t)boxed_gtype;
  linux_sub_push_prop(def, p);
}

MOONBIT_FFI_EXPORT void linux_subclass_add_prop_enum(
    uint64_t def_ptr, moonbit_string_t name, uint64_t enum_gtype,
    int32_t def_v) {
  linux_subclass_def_t *def = (linux_subclass_def_t *)(uintptr_t)def_ptr;
  if (def == NULL) return;
  linux_prop_def_t p;
  memset(&p, 0, sizeof(p));
  p.kind = LINUX_PROP_ENUM;
  p.name = linux_string_to_utf8(name);
  p.prop_gtype = (size_t)enum_gtype;
  p.def_int = def_v;
  linux_sub_push_prop(def, p);
}

MOONBIT_FFI_EXPORT void linux_subclass_add_prop_flags(
    uint64_t def_ptr, moonbit_string_t name, uint64_t flags_gtype,
    uint32_t def_v) {
  linux_subclass_def_t *def = (linux_subclass_def_t *)(uintptr_t)def_ptr;
  if (def == NULL) return;
  linux_prop_def_t p;
  memset(&p, 0, sizeof(p));
  p.kind = LINUX_PROP_FLAGS;
  p.name = linux_string_to_utf8(name);
  p.prop_gtype = (size_t)flags_gtype;
  p.def_uint = def_v;
  linux_sub_push_prop(def, p);
}

MOONBIT_FFI_EXPORT void linux_subclass_add_prop_variant(
    uint64_t def_ptr, moonbit_string_t name, moonbit_string_t vtype) {
  linux_subclass_def_t *def = (linux_subclass_def_t *)(uintptr_t)def_ptr;
  if (def == NULL) return;
  linux_prop_def_t p;
  memset(&p, 0, sizeof(p));
  p.kind = LINUX_PROP_VARIANT;
  p.name = linux_string_to_utf8(name);
  p.def_str = linux_string_to_utf8(vtype);
  linux_sub_push_prop(def, p);
}

MOONBIT_FFI_EXPORT void linux_subclass_add_signal_typed(
    uint64_t def_ptr, moonbit_string_t name, uint64_t return_type,
    uint64_t *param_types, int32_t n_params) {
  linux_subclass_def_t *def = (linux_subclass_def_t *)(uintptr_t)def_ptr;
  if (def == NULL) return;
  if (def->n_signals == def->cap_signals) {
    int32_t nc = def->cap_signals == 0 ? 4 : def->cap_signals * 2;
    linux_signal_def_t *grown = (linux_signal_def_t *)realloc(
        def->signals, (size_t)nc * sizeof(linux_signal_def_t));
    if (grown == NULL) return;
    def->signals = grown;
    def->cap_signals = nc;
  }
  linux_signal_def_t sd;
  sd.name = linux_string_to_utf8(name);
  sd.return_type = (size_t)return_type;
  int32_t eff_n = n_params > 0 ? n_params : 0;
  if (param_types != NULL && eff_n > 0) {
    int32_t arr_len = Moonbit_array_length(param_types);
    if (eff_n > arr_len) {
      eff_n = arr_len;
    }
  } else {
    eff_n = 0;
  }
  sd.n_params = (unsigned)eff_n;
  sd.param_types = NULL;
  if (sd.n_params > 0 && param_types != NULL) {
    sd.param_types = (size_t *)calloc(sd.n_params, sizeof(size_t));
    if (sd.param_types != NULL) {
      for (unsigned i = 0; i < sd.n_params; i++) {
        sd.param_types[i] = (size_t)param_types[i];
      }
    } else {
      sd.n_params = 0;
    }
  }
  def->signals[def->n_signals++] = sd;
}

MOONBIT_FFI_EXPORT void linux_subclass_add_signal_void(
    uint64_t def_ptr, moonbit_string_t name) {
  linux_subclass_add_signal_typed(def_ptr, name, LINUX_G_TYPE_NONE, NULL, 0);
}

MOONBIT_FFI_EXPORT void linux_subclass_add_interface(
    uint64_t def_ptr, uint64_t iface_type, void *invoke, void *closure) {
  linux_subclass_def_t *def = (linux_subclass_def_t *)(uintptr_t)def_ptr;
  if (def == NULL || iface_type == 0 || invoke == NULL || closure == NULL) {
    return;
  }
  if (def->n_ifaces == def->cap_ifaces) {
    int32_t nc = def->cap_ifaces == 0 ? 4 : def->cap_ifaces * 2;
    def->ifaces = (linux_iface_def_t *)realloc(
        def->ifaces, (size_t)nc * sizeof(linux_iface_def_t));
    def->cap_ifaces = nc;
  }
  linux_iface_def_t id;
  id.iface_type = (size_t)iface_type;
  id.init_cb = linux_cb_new(invoke, closure);
  def->ifaces[def->n_ifaces++] = id;
}

MOONBIT_FFI_EXPORT void linux_subclass_add_class_init_hook(
    uint64_t def_ptr, void *invoke, void *closure) {
  linux_subclass_def_t *def = (linux_subclass_def_t *)(uintptr_t)def_ptr;
  if (def == NULL || invoke == NULL || closure == NULL) return;
  if (def->n_class_hooks == def->cap_class_hooks) {
    int32_t nc = def->cap_class_hooks == 0 ? 4 : def->cap_class_hooks * 2;
    def->class_init_hooks = (linux_cb **)realloc(
        def->class_init_hooks, (size_t)nc * sizeof(linux_cb *));
    def->cap_class_hooks = nc;
  }
  def->class_init_hooks[def->n_class_hooks++] = linux_cb_new(invoke, closure);
}

static void linux_subclass_def_free(linux_subclass_def_t *def) {
  if (def == NULL) {
    return;
  }
  free(def->type_name);
  for (int32_t i = 0; i < def->n_props; i++) {
    free(def->props[i].name);
    free(def->props[i].def_str);
  }
  free(def->props);
  for (int32_t i = 0; i < def->n_signals; i++) {
    free(def->signals[i].name);
    free(def->signals[i].param_types);
  }
  free(def->signals);
  for (int32_t i = 0; i < def->n_ifaces; i++) {
    if (def->ifaces[i].init_cb != NULL) {
      linux_cb_destroy_notify(def->ifaces[i].init_cb);
    }
  }
  free(def->ifaces);
  for (int32_t i = 0; i < def->n_class_hooks; i++) {
    if (def->class_init_hooks[i] != NULL) {
      linux_cb_destroy_notify(def->class_init_hooks[i]);
    }
  }
  free(def->class_init_hooks);
  if (def->get_prop_cb != NULL) linux_cb_destroy_notify(def->get_prop_cb);
  if (def->set_prop_cb != NULL) linux_cb_destroy_notify(def->set_prop_cb);
  if (def->init_cb != NULL) linux_cb_destroy_notify(def->init_cb);
  if (def->dispose_cb != NULL) linux_cb_destroy_notify(def->dispose_cb);
  if (def->finalize_cb != NULL) linux_cb_destroy_notify(def->finalize_cb);
  if (def->lm_get_n_items_cb != NULL) {
    linux_cb_destroy_notify(def->lm_get_n_items_cb);
  }
  if (def->lm_get_item_cb != NULL) {
    linux_cb_destroy_notify(def->lm_get_item_cb);
  }
  free(def);
}

MOONBIT_FFI_EXPORT void linux_subclass_set_handlers(
    uint64_t def_ptr, void *get_invoke, void *get_closure, void *set_invoke,
    void *set_closure) {
  linux_subclass_def_t *def = (linux_subclass_def_t *)(uintptr_t)def_ptr;
  if (def == NULL) return;
  if (get_invoke != NULL && get_closure != NULL) {
    if (def->get_prop_cb != NULL) {
      linux_cb_destroy_notify(def->get_prop_cb);
    }
    def->get_prop_cb = linux_cb_new(get_invoke, get_closure);
  }
  if (set_invoke != NULL && set_closure != NULL) {
    if (def->set_prop_cb != NULL) {
      linux_cb_destroy_notify(def->set_prop_cb);
    }
    def->set_prop_cb = linux_cb_new(set_invoke, set_closure);
  }
}

MOONBIT_FFI_EXPORT void linux_subclass_set_init(uint64_t def_ptr, void *invoke,
                                                void *closure) {
  linux_subclass_def_t *def = (linux_subclass_def_t *)(uintptr_t)def_ptr;
  if (def != NULL && invoke != NULL && closure != NULL) {
    if (def->init_cb != NULL) {
      linux_cb_destroy_notify(def->init_cb);
    }
    def->init_cb = linux_cb_new(invoke, closure);
  }
}

MOONBIT_FFI_EXPORT void linux_subclass_set_dispose(uint64_t def_ptr,
                                                   void *invoke,
                                                   void *closure) {
  linux_subclass_def_t *def = (linux_subclass_def_t *)(uintptr_t)def_ptr;
  if (def != NULL && invoke != NULL && closure != NULL) {
    if (def->dispose_cb != NULL) {
      linux_cb_destroy_notify(def->dispose_cb);
    }
    def->dispose_cb = linux_cb_new(invoke, closure);
  }
}

MOONBIT_FFI_EXPORT void linux_subclass_set_finalize(uint64_t def_ptr,
                                                    void *invoke,
                                                    void *closure) {
  linux_subclass_def_t *def = (linux_subclass_def_t *)(uintptr_t)def_ptr;
  if (def != NULL && invoke != NULL && closure != NULL) {
    if (def->finalize_cb != NULL) {
      linux_cb_destroy_notify(def->finalize_cb);
    }
    def->finalize_cb = linux_cb_new(invoke, closure);
  }
}

MOONBIT_FFI_EXPORT void linux_subclass_set_list_model(
    uint64_t def_ptr, uint64_t item_type, void *get_n_invoke,
    void *get_n_closure, void *get_item_invoke, void *get_item_closure) {
  linux_subclass_def_t *def = (linux_subclass_def_t *)(uintptr_t)def_ptr;
  if (def == NULL) {
    return;
  }
  def->has_list_model = 1;
  def->lm_item_type = (size_t)item_type;
  if (get_n_invoke != NULL && get_n_closure != NULL) {
    if (def->lm_get_n_items_cb != NULL) {
      linux_cb_destroy_notify(def->lm_get_n_items_cb);
    }
    def->lm_get_n_items_cb = linux_cb_new(get_n_invoke, get_n_closure);
  }
  if (get_item_invoke != NULL && get_item_closure != NULL) {
    if (def->lm_get_item_cb != NULL) {
      linux_cb_destroy_notify(def->lm_get_item_cb);
    }
    def->lm_get_item_cb = linux_cb_new(get_item_invoke, get_item_closure);
  }
}

MOONBIT_FFI_EXPORT uint64_t linux_subclass_register(uint64_t def_ptr) {
  linux_subclass_def_t *def = (linux_subclass_def_t *)(uintptr_t)def_ptr;
  if (def == NULL) {
    return 0;
  }
  if (def->type_name == NULL) {
    linux_subclass_def_free(def);
    return 0;
  }
  size_t existing = g_type_from_name(def->type_name);
  if (existing != 0) {
    linux_subclass_def_free(def);
    return (uint64_t)existing;
  }
  linux_gtype_query_t q;
  memset(&q, 0, sizeof(q));
  g_type_query(def->parent_type, &q);
  if (q.class_size == 0 || q.instance_size == 0) {
    linux_subclass_def_free(def);
    return 0;
  }
  pthread_mutex_lock(&linux_sub_mu);
  if (linux_sub_count == linux_sub_cap) {
    int32_t nc = linux_sub_cap == 0 ? 8 : linux_sub_cap * 2;
    linux_subclass_def_t **grown = (linux_subclass_def_t **)realloc(
        linux_sub_defs, (size_t)nc * sizeof(linux_subclass_def_t *));
    if (grown == NULL) {
      pthread_mutex_unlock(&linux_sub_mu);
      linux_subclass_def_free(def);
      return 0;
    }
    linux_sub_defs = grown;
    linux_sub_cap = nc;
  }
  int32_t slot = linux_sub_count++;
  linux_sub_defs[slot] = def;
  size_t gt = g_type_register_static_simple(
      def->parent_type, def->type_name, q.class_size,
      linux_subclass_class_init, q.instance_size,
      linux_subclass_instance_init, 0);
  if (gt == 0) {
    linux_sub_defs[slot] = NULL;
    if (slot == linux_sub_count - 1) {
      linux_sub_count--;
    }
    pthread_mutex_unlock(&linux_sub_mu);
    linux_subclass_def_free(def);
    return 0;
  }
  def->gtype = gt;
  pthread_mutex_unlock(&linux_sub_mu);
  if (gt != 0 && def->has_list_model) {
    linux_ginterface_info_t info;
    memset(&info, 0, sizeof(info));
    info.interface_init = linux_subclass_list_model_iface_init;
    g_type_add_interface_static(gt, g_list_model_get_type(), &info);
  }
  if (gt != 0) {
    for (int32_t i = 0; i < def->n_ifaces; i++) {
      linux_ginterface_info_t info;
      memset(&info, 0, sizeof(info));
      info.interface_init = linux_subclass_custom_iface_init;
      info.interface_data = (void *)&def->ifaces[i];
      g_type_add_interface_static(gt, def->ifaces[i].iface_type, &info);
    }
  }
  return (uint64_t)gt;
}

MOONBIT_FFI_EXPORT void linux_subclass_out_int64(uint64_t gval_ctx, int64_t v) {
  linux_value_set_int64_val((void *)(uintptr_t)gval_ctx, v);
}

MOONBIT_FFI_EXPORT void linux_subclass_out_uint(uint64_t gval_ctx, uint32_t v) {
  linux_value_set_uint_val((void *)(uintptr_t)gval_ctx, v);
}

MOONBIT_FFI_EXPORT void linux_subclass_out_float(uint64_t gval_ctx, float v) {
  linux_value_set_float_val((void *)(uintptr_t)gval_ctx, v);
}

MOONBIT_FFI_EXPORT void linux_subclass_out_value_object(uint64_t gval_ctx,
                                                         void *wrapped) {
  linux_value_set_object_val((void *)(uintptr_t)gval_ctx,
                             linux_unwrap_gobject(wrapped));
}

MOONBIT_FFI_EXPORT void linux_subclass_out_value_boxed(uint64_t gval_ctx,
                                                        void *wrapped) {
  linux_value_set_boxed_val((void *)(uintptr_t)gval_ctx,
                            linux_unwrap_boxed(wrapped));
}

MOONBIT_FFI_EXPORT void linux_subclass_out_enum(uint64_t gval_ctx, int32_t v) {
  linux_value_set_enum_val((void *)(uintptr_t)gval_ctx, v);
}

MOONBIT_FFI_EXPORT void linux_subclass_out_flags(uint64_t gval_ctx,
                                                  uint32_t v) {
  linux_value_set_flags_val((void *)(uintptr_t)gval_ctx, v);
}

MOONBIT_FFI_EXPORT void linux_subclass_out_variant(uint64_t gval_ctx,
                                                    void *wrapped) {
  linux_value_set_variant_val((void *)(uintptr_t)gval_ctx,
                              linux_unwrap_boxed(wrapped));
}

MOONBIT_FFI_EXPORT void linux_subclass_out_string(uint64_t gval_ctx,
                                                  moonbit_string_t s) {
  char buf[256];
  char *u = linux_string_to_utf8_buf(s, buf, sizeof(buf));
  linux_value_set_string_val((void *)(uintptr_t)gval_ctx, u);
  if (u != buf) free(u);
}

MOONBIT_FFI_EXPORT void linux_subclass_out_int(uint64_t gval_ctx, int32_t v) {
  linux_value_set_int_val((void *)(uintptr_t)gval_ctx, v);
}

MOONBIT_FFI_EXPORT void linux_subclass_out_bool(uint64_t gval_ctx, int32_t v) {
  linux_value_set_bool_val((void *)(uintptr_t)gval_ctx, v);
}

MOONBIT_FFI_EXPORT void linux_subclass_out_double(uint64_t gval_ctx, double v) {
  linux_value_set_double_val((void *)(uintptr_t)gval_ctx, v);
}

MOONBIT_FFI_EXPORT void linux_subclass_out_gobject(uint64_t ctx,
                                                   void *wrapped) {
  void *raw = linux_unwrap_gobject(wrapped);
  if (raw != NULL && ctx != 0) {
    *(void **)(uintptr_t)ctx = g_object_ref(raw);
  }
}

MOONBIT_FFI_EXPORT void linux_list_model_items_changed(void *wrapped,
                                                       uint32_t pos,
                                                       uint32_t rm,
                                                       uint32_t add) {
  void *obj = linux_unwrap_gobject(wrapped);
  if (obj != NULL) {
    LINUX_GIL_RELEASE_SCOPE;
    g_list_model_items_changed(obj, (unsigned)pos, (unsigned)rm, (unsigned)add);
  }
}

MOONBIT_FFI_EXPORT void linux_object_set_data_closure(
    void *wrapped, moonbit_string_t key, void *invoke, void *closure) {
  void *obj = linux_unwrap_gobject(wrapped);
  char kbuf[128];
  char *k = linux_string_to_utf8_buf(key, kbuf, sizeof(kbuf));
  if (obj != NULL && k != NULL) {
    uint32_t q = g_quark_from_string(k);
    linux_cb *cb = linux_cb_new(invoke, closure);
    LINUX_GIL_RELEASE_SCOPE;
    g_object_set_qdata_full(obj, q, cb, linux_cb_destroy_notify);
  }
  if (k != kbuf) free(k);
}

static void linux_qdata_cleanup_notify(void *data) {
  linux_cb *cb = (linux_cb *)data;
  if (cb == NULL) {
    return;
  }
  {
    LINUX_GIL_HOLD_SCOPE;
    void *closure = cb->closure;
    void *invoke = cb->invoke;
    if (closure != NULL && invoke != NULL) {
      moonbit_incref(closure);
      ((void (*)(void *))invoke)(closure);
      moonbit_decref(closure);
    }
  }
  linux_cb_destroy_notify(cb);
}

MOONBIT_FFI_EXPORT void linux_object_set_qdata_cleanup(
    void *wrapped, moonbit_string_t key, void *invoke, void *closure) {
  void *obj = linux_unwrap_gobject(wrapped);
  char kbuf[128];
  char *k = linux_string_to_utf8_buf(key, kbuf, sizeof(kbuf));
  if (obj != NULL && k != NULL) {
    uint32_t q = g_quark_from_string(k);
    linux_cb *cb = linux_cb_new(invoke, closure);
    LINUX_GIL_RELEASE_SCOPE;
    g_object_set_qdata_full(obj, q, cb, linux_qdata_cleanup_notify);
  }
  if (k != kbuf) free(k);
}

MOONBIT_FFI_EXPORT void linux_object_clear_qdata(void *wrapped,
                                                 moonbit_string_t key) {
  void *obj = linux_unwrap_gobject(wrapped);
  char kbuf[128];
  char *k = linux_string_to_utf8_buf(key, kbuf, sizeof(kbuf));
  if (obj != NULL && k != NULL) {
    uint32_t q = g_quark_from_string(k);
    LINUX_GIL_RELEASE_SCOPE;
    g_object_set_qdata_full(obj, q, NULL, NULL);
  }
  if (k != kbuf) free(k);
}

MOONBIT_FFI_EXPORT int32_t linux_object_invoke_data_closure(
    void *wrapped, moonbit_string_t key) {
  void *obj = linux_unwrap_gobject(wrapped);
  char kbuf[128];
  char *k = linux_string_to_utf8_buf(key, kbuf, sizeof(kbuf));
  int32_t found = 0;
  if (obj != NULL && k != NULL) {
    uint32_t q = g_quark_from_string(k);
    linux_cb *cb = (linux_cb *)g_object_get_qdata(obj, q);
    if (cb != NULL) {
      LINUX_GIL_HOLD_SCOPE;
      void *closure = cb->closure;
      void *invoke = cb->invoke;
      if (closure != NULL && invoke != NULL) {
        moonbit_incref(closure);
        ((void (*)(void *))invoke)(closure);
        moonbit_decref(closure);
        found = 1;
      }
    }
  }
  if (k != kbuf) free(k);
  return found;
}
