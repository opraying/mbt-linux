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
  LINUX_PROP_DOUBLE = 4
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
} linux_prop_def_t;

typedef struct {
  size_t gtype;
  size_t parent_type;
  char *type_name;
  linux_prop_def_t *props;
  int32_t n_props;
  int32_t cap_props;
  char **signals;
  int32_t n_signals;
  int32_t cap_signals;
  linux_cb *get_prop_cb; /* (obj, name, kind, ctx) -> void */
  linux_cb *set_prop_cb; /* (obj, name, kind, i64_val, f64_val, str_val) -> void */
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
  if (closure == NULL) {
    return;
  }
  void *wobj = linux_wrap_gobject_none(object);
  moonbit_string_t pname = linux_utf8_to_string(pd->name, 0);
  int64_t ival = 0;
  double dval = 0.0;
  moonbit_string_t sval = moonbit_make_string_raw(0);
  if (pd->kind == LINUX_PROP_STRING) {
    const char *raw = linux_value_get_string_val(value);
    moonbit_decref(sval);
    sval = raw != NULL ? linux_utf8_to_string(raw, 0) : linux_null_string();
  } else if (pd->kind == LINUX_PROP_INT) {
    ival = (int64_t)linux_value_get_int_val(value);
  } else if (pd->kind == LINUX_PROP_BOOL) {
    ival = linux_value_get_bool_val(value) ? 1 : 0;
  } else if (pd->kind == LINUX_PROP_DOUBLE) {
    dval = linux_value_get_double_val(value);
  }
  moonbit_incref(closure);
  ((void (*)(void *, void *, moonbit_string_t, int32_t, int64_t, double,
             moonbit_string_t))def->set_prop_cb->invoke)(
      closure, wobj, pname, pd->kind, ival, dval, sval);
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
  if (closure == NULL) {
    return;
  }
  void *wobj = linux_wrap_gobject_none(object);
  moonbit_string_t pname = linux_utf8_to_string(pd->name, 0);
  moonbit_incref(closure);
  ((void (*)(void *, void *, moonbit_string_t, int32_t, uint64_t))
       def->get_prop_cb->invoke)(closure, wobj, pname, pd->kind,
                                 (uint64_t)(uintptr_t)value);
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
    if (closure != NULL) {
      moonbit_incref(closure);
      ((void (*)(void *, uint64_t))def->dispose_cb->invoke)(
          closure, (uint64_t)(uintptr_t)object);
      moonbit_decref(closure);
    }
  }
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
    if (closure != NULL) {
      moonbit_incref(closure);
      ((void (*)(void *, uint64_t))def->finalize_cb->invoke)(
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
    if (closure != NULL) {
      void *wobj = linux_wrap_gobject_none(list);
      moonbit_incref(closure);
      n = ((uint32_t (*)(void *, void *))def->lm_get_n_items_cb->invoke)(
          closure, wobj);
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
    if (closure != NULL) {
      void *wobj = linux_wrap_gobject_none(list);
      moonbit_incref(closure);
      ((void (*)(void *, void *, uint32_t, uint64_t))
           def->lm_get_item_cb->invoke)(closure, wobj, (uint32_t)position,
                                        (uint64_t)(uintptr_t)&out_obj);
      moonbit_decref(closure);
    }
  }
  return out_obj;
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
    }
    if (pspec != NULL) {
      g_object_class_install_property(klass, (unsigned)(i + 1), pspec);
    }
  }
  for (int32_t i = 0; i < def->n_signals; i++) {
    g_signal_newv(def->signals[i], gt, LINUX_G_SIGNAL_RUN_LAST, NULL, NULL,
                  NULL, NULL, LINUX_G_TYPE_NONE, 0, NULL);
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
  if (closure != NULL) {
    moonbit_incref(closure);
    ((void (*)(void *, uint64_t))def->init_cb->invoke)(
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

MOONBIT_FFI_EXPORT void linux_subclass_add_signal_void(
    uint64_t def_ptr, moonbit_string_t name) {
  linux_subclass_def_t *def = (linux_subclass_def_t *)(uintptr_t)def_ptr;
  if (def == NULL) return;
  if (def->n_signals == def->cap_signals) {
    int32_t nc = def->cap_signals == 0 ? 4 : def->cap_signals * 2;
    def->signals = (char **)realloc(def->signals, (size_t)nc * sizeof(char *));
    def->cap_signals = nc;
  }
  def->signals[def->n_signals++] = linux_string_to_utf8(name);
}

MOONBIT_FFI_EXPORT void linux_subclass_set_handlers(
    uint64_t def_ptr, void *get_invoke, void *get_closure, void *set_invoke,
    void *set_closure) {
  linux_subclass_def_t *def = (linux_subclass_def_t *)(uintptr_t)def_ptr;
  if (def == NULL) return;
  if (get_invoke != NULL && get_closure != NULL) {
    def->get_prop_cb = linux_cb_new(get_invoke, get_closure);
  }
  if (set_invoke != NULL && set_closure != NULL) {
    def->set_prop_cb = linux_cb_new(set_invoke, set_closure);
  }
}

MOONBIT_FFI_EXPORT void linux_subclass_set_init(uint64_t def_ptr, void *invoke,
                                                void *closure) {
  linux_subclass_def_t *def = (linux_subclass_def_t *)(uintptr_t)def_ptr;
  if (def != NULL && invoke != NULL && closure != NULL) {
    def->init_cb = linux_cb_new(invoke, closure);
  }
}

MOONBIT_FFI_EXPORT void linux_subclass_set_dispose(uint64_t def_ptr,
                                                   void *invoke,
                                                   void *closure) {
  linux_subclass_def_t *def = (linux_subclass_def_t *)(uintptr_t)def_ptr;
  if (def != NULL && invoke != NULL && closure != NULL) {
    def->dispose_cb = linux_cb_new(invoke, closure);
  }
}

MOONBIT_FFI_EXPORT void linux_subclass_set_finalize(uint64_t def_ptr,
                                                    void *invoke,
                                                    void *closure) {
  linux_subclass_def_t *def = (linux_subclass_def_t *)(uintptr_t)def_ptr;
  if (def != NULL && invoke != NULL && closure != NULL) {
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
    def->lm_get_n_items_cb = linux_cb_new(get_n_invoke, get_n_closure);
  }
  if (get_item_invoke != NULL && get_item_closure != NULL) {
    def->lm_get_item_cb = linux_cb_new(get_item_invoke, get_item_closure);
  }
}

MOONBIT_FFI_EXPORT uint64_t linux_subclass_register(uint64_t def_ptr) {
  linux_subclass_def_t *def = (linux_subclass_def_t *)(uintptr_t)def_ptr;
  if (def == NULL || def->type_name == NULL) {
    return 0;
  }
  size_t existing = g_type_from_name(def->type_name);
  if (existing != 0) {
    return (uint64_t)existing;
  }
  linux_gtype_query_t q;
  memset(&q, 0, sizeof(q));
  g_type_query(def->parent_type, &q);
  if (q.class_size == 0 || q.instance_size == 0) {
    return 0;
  }
  pthread_mutex_lock(&linux_sub_mu);
  if (linux_sub_count == linux_sub_cap) {
    int32_t nc = linux_sub_cap == 0 ? 8 : linux_sub_cap * 2;
    linux_sub_defs = (linux_subclass_def_t **)realloc(
        linux_sub_defs, (size_t)nc * sizeof(linux_subclass_def_t *));
    linux_sub_cap = nc;
  }
  linux_sub_defs[linux_sub_count++] = def;
  size_t gt = g_type_register_static_simple(
      def->parent_type, def->type_name, q.class_size,
      linux_subclass_class_init, q.instance_size,
      linux_subclass_instance_init, 0);
  def->gtype = gt;
  pthread_mutex_unlock(&linux_sub_mu);
  if (gt != 0 && def->has_list_model) {
    linux_ginterface_info_t info;
    memset(&info, 0, sizeof(info));
    info.interface_init = linux_subclass_list_model_iface_init;
    g_type_add_interface_static(gt, g_list_model_get_type(), &info);
  }
  return (uint64_t)gt;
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

MOONBIT_FFI_EXPORT int32_t linux_object_invoke_data_closure(
    void *wrapped, moonbit_string_t key) {
  void *obj = linux_unwrap_gobject(wrapped);
  char kbuf[128];
  char *k = linux_string_to_utf8_buf(key, kbuf, sizeof(kbuf));
  int32_t found = 0;
  if (obj != NULL && k != NULL) {
    uint32_t q = g_quark_from_string(k);
    linux_cb *cb = (linux_cb *)g_object_get_qdata(obj, q);
    if (cb != NULL && cb->closure != NULL) {
      moonbit_incref(cb->closure);
      ((void (*)(void *))cb->invoke)(cb->closure);
      moonbit_decref(cb->closure);
      found = 1;
    }
  }
  if (k != kbuf) free(k);
  return found;
}
