/*
 * MoonBit <-> GLib / GObject runtime.
 *
 * Object values on the MoonBit side are `moonbit_make_external_object`
 * payloads (never `#external`: that would suppress the MoonBit decref and the
 * finalizer would never run). Their finalizers drop the GObject reference /
 * free the boxed value.
 *
 * Ownership rules for `linux_wrap_gobject_*`:
 *   full  the caller already owns one reference. A floating one is sunk.
 *   none  the callee returned a borrowed (or floating) reference. We take our
 *         own with g_object_ref_sink: that sinks a floating reference (so a
 *         fresh GtkWidget is owned exactly once) and just refs everything else.
 *
 * GLib is never included. Every prototype below is the stable ABI.
 */

#include "runtime.h"

#include <errno.h>
#include <pthread.h>
#include <sched.h>
#include <stdatomic.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#if defined(__aarch64__)
#include <arm_neon.h>
#elif defined(__x86_64__) || defined(__SSE2__)
#include <emmintrin.h>
#endif

/* --- headerless GLib / Gio ABI ----------------------------------------- */
typedef size_t linux_gtype_t;

void *g_object_ref(void *object);
void g_object_unref(void *object);
void *g_object_ref_sink(void *object);
int g_object_is_floating(void *object);
void g_object_weak_ref(void *object, void (*notify)(void *, void *), void *data);
void g_object_weak_unref(void *object, void (*notify)(void *, void *), void *data);
void *g_object_new_with_properties(linux_gtype_t type, unsigned n,
                                   const char *names[], const void *values);
void g_object_set_property(void *object, const char *name, const void *value);
void g_object_get_property(void *object, const char *name, void *value);
void *g_boxed_copy(linux_gtype_t type, const void *boxed);
void g_boxed_free(linux_gtype_t type, void *boxed);
void g_error_free(void *error);
const char *g_quark_to_string(uint32_t quark);
void g_free(void *mem);
void *g_malloc0(size_t n_bytes);
void *g_strdup(const char *str);
void g_list_free(void *list);
void g_slist_free(void *list);
void g_strfreev(char **str_array);
void *g_bytes_new(const void *data, size_t size);
const void *g_bytes_get_data(void *bytes, size_t *size);
void *g_bytes_ref(void *bytes);
void g_bytes_unref(void *bytes);
size_t g_bytes_get_type(void);
const char *g_variant_get_string(void *value, size_t *length);
void *g_cancellable_new(void);
void g_cancellable_cancel(void *cancellable);
unsigned long g_signal_connect_data(void *instance, const char *signal,
                                    void *handler, void *data,
                                    void (*destroy)(void *, void *),
                                    unsigned flags);
void g_signal_handler_disconnect(void *instance, unsigned long id);
void g_signal_handler_block(void *instance, unsigned long id);
void g_signal_handler_unblock(void *instance, unsigned long id);
int g_signal_handler_is_connected(void *instance, unsigned long id);
void g_signal_emit_by_name(void *instance, const char *signal, ...);
unsigned g_idle_add_full(int priority, int (*fn)(void *), void *data,
                         void (*notify)(void *));
unsigned g_timeout_add_full(int priority, unsigned interval,
                            int (*fn)(void *), void *data,
                            void (*notify)(void *));
unsigned g_timeout_add(unsigned interval, int (*fn)(void *), void *data);
int g_source_remove(unsigned id);
void *g_main_loop_new(void *context, int is_running);
void g_main_loop_run(void *loop);
void g_main_loop_quit(void *loop);
void g_main_loop_unref(void *loop);
int g_main_context_iteration(void *context, int may_block);
void *g_main_context_default(void);
void g_main_context_wakeup(void *context);
void g_main_context_invoke_full(void *context, int priority,
                                int (*function)(void *), void *data,
                                void (*notify)(void *));
int g_main_context_acquire(void *context);
void g_main_context_release(void *context);
int g_main_context_prepare(void *context, int *priority);
int g_main_context_query(void *context, int max_priority, int *timeout_,
                         void *fds, int n_fds);
int g_main_context_check(void *context, int max_priority, void *fds, int n_fds);
void g_main_context_dispatch(void *context);
int g_poll(void *fds, unsigned nfds, int timeout);
int g_application_run(void *application, int argc, char **argv);
linux_gtype_t g_type_from_name(const char *name);
const char *g_type_name(linux_gtype_t type);
const char *g_type_name_from_instance(void *instance);
int g_type_check_instance_is_a(void *instance, linux_gtype_t iface_type);
int g_type_is_a(linux_gtype_t type, linux_gtype_t is_a_type);
void *g_value_init(void *value, linux_gtype_t type);
void g_value_unset(void *value);
void g_value_set_string(void *value, const char *v);
const char *g_value_get_string(const void *value);
void g_value_set_int(void *value, int v);
int g_value_get_int(const void *value);
void g_value_set_int64(void *value, int64_t v);
int64_t g_value_get_int64(const void *value);
void g_value_set_uint(void *value, unsigned v);
unsigned g_value_get_uint(const void *value);
void g_value_set_boolean(void *value, int v);
int g_value_get_boolean(const void *value);
void g_value_set_float(void *value, float v);
float g_value_get_float(const void *value);
void g_value_set_double(void *value, double v);
double g_value_get_double(const void *value);
void g_value_set_object(void *value, void *v);
void *g_value_get_object(const void *value);
void g_value_set_boxed(void *value, const void *v);
void *g_value_get_boxed(const void *value);
void *g_value_dup_boxed(const void *value);
void g_value_set_enum(void *value, int v);
int g_value_get_enum(const void *value);
void g_value_set_flags(void *value, unsigned v);
unsigned g_value_get_flags(const void *value);
void g_value_set_variant(void *value, void *v);
void *g_value_get_variant(const void *value);
void *g_value_dup_variant(const void *value);
void g_value_copy(const void *src_value, void *dest_value);
size_t g_value_get_type(void);
void *g_variant_ref_sink(void *value);
void g_variant_unref(void *value);
void *g_object_class_find_property(void *oclass, const char *property_name);
void *g_type_class_ref(linux_gtype_t type);
void g_type_class_unref(void *g_class);
void *g_closure_new_simple(unsigned sizeof_closure, void *data);
void *g_closure_ref(void *closure);
void g_closure_sink(void *closure);
void g_closure_set_marshal(void *closure, void *marshal);
void g_closure_add_finalize_notifier(void *closure, void *notify_data,
                                     void (*notify_func)(void *, void *));
void g_signal_emitv(const void *instance_and_params, unsigned signal_id,
                    uint32_t detail, void *return_value);
unsigned g_signal_lookup(const char *name, linux_gtype_t itype);
void *g_weak_ref_get(void *weak);
void g_weak_ref_init(void *weak, void *object);
void g_weak_ref_clear(void *weak);

/* Fundamental GTypes: G_TYPE_MAKE_FUNDAMENTAL(n) = n << 2. */
#define LINUX_G_TYPE_BOOLEAN ((linux_gtype_t)(5 << 2))
#define LINUX_G_TYPE_INT ((linux_gtype_t)(6 << 2))
#define LINUX_G_TYPE_UINT ((linux_gtype_t)(7 << 2))
#define LINUX_G_TYPE_INT64 ((linux_gtype_t)(10 << 2))
#define LINUX_G_TYPE_FLOAT ((linux_gtype_t)(14 << 2))
#define LINUX_G_TYPE_DOUBLE ((linux_gtype_t)(15 << 2))
#define LINUX_G_TYPE_STRING ((linux_gtype_t)(16 << 2))
#define LINUX_G_TYPE_OBJECT ((linux_gtype_t)(20 << 2))
#define LINUX_G_TYPE_VARIANT ((linux_gtype_t)(21 << 2))
#define LINUX_G_PRIORITY_HIGH (-100)
#define LINUX_G_PRIORITY_DEFAULT 0

/* --- Accounting (leak checks in tests) -------------------------------- */
static _Atomic int64_t linux_live_gobjects_n = 0;
static _Atomic int64_t linux_live_boxed_n = 0;
static _Atomic int64_t linux_live_closures_n = 0;

void linux_drain_deferred_releases(void);

MOONBIT_FFI_EXPORT int32_t linux_live_gobjects(void) {
  linux_drain_deferred_releases();
  return (int32_t)atomic_load(&linux_live_gobjects_n);
}
MOONBIT_FFI_EXPORT int32_t linux_live_boxed(void) {
  linux_drain_deferred_releases();
  return (int32_t)atomic_load(&linux_live_boxed_n);
}
MOONBIT_FFI_EXPORT int32_t linux_live_closures(void) {
  linux_drain_deferred_releases();
  return (int32_t)atomic_load(&linux_live_closures_n);
}

/* --- Scoped MoonBit GIL -------------------------------------------------
 *
 * Per-thread state; invariant: the thread holds `linux_gil` (exactly once)
 * iff LINUX_GIL_HELD(), i.e. linux_gil_depth > 0 || linux_gil_base != 0.
 *
 * While no foreign-callback source is live (`linux_gil_sources == 0`) the home
 * thread runs completely lock-free: release / restore / enter / exit never
 * touch the mutex. As soon as a signal handler or main-loop source is live the
 * home thread adopts the GIL (`linux_gil_base = 1`) and releases it around
 * every foreign call. On restore we ALWAYS re-acquire the mutex before
 * `linux_gil_maybe_drop()`: skipping the lock would race with a foreign thread
 * that decremented `linux_gil_sources` to 0 before releasing the mutex.
 */
static pthread_mutex_t linux_gil = PTHREAD_MUTEX_INITIALIZER;
typedef struct {
  int32_t depth;
  int32_t base;
  int32_t foreign;
  int8_t is_home; /* 0 = unknown, 1 = home, -1 = foreign */
} linux_gil_tls_t;
static _Thread_local linux_gil_tls_t linux_gil_tls = {0, 0, 0, 0};
static _Atomic int64_t linux_gil_sources = 0;
static _Atomic int32_t linux_gil_waiters = 0;
static _Atomic int32_t linux_gil_foreign_active = 0;

/* Same-thread _Thread_local deferred native release queue so GC finalizers
 * never release the GIL or synchronously invoke arbitrary g_object_unref /
 * g_boxed_free / dispose / weak_notify callbacks inside moonbit_decref,
 * while preserving thread affinity (GTK4/GDK/Cairo/Pango stay on home thread). */
#define LINUX_DEFERRED_NATIVE_INLINE 64
enum {
  LINUX_DEFER_REL_GOBJECT = 0,
  LINUX_DEFER_REL_BOXED = 1,
  LINUX_DEFER_REL_WAKER = 2,
};
typedef struct {
  void *ptr;
  size_t gtype;
  void *free_fn;
  uint8_t kind;
} linux_deferred_rel_item_t;
typedef struct {
  linux_deferred_rel_item_t inline_buf[LINUX_DEFERRED_NATIVE_INLINE];
  linux_deferred_rel_item_t *heap_buf;
  size_t heap_cap;
  size_t len;
  int32_t drain_depth;
  int32_t tls_registered;
} linux_deferred_native_tls_t;
static _Thread_local linux_deferred_native_tls_t linux_deferred_native_tls = {
    {{NULL, 0, NULL, 0}}, NULL, 0, 0, 0, 0};
static _Atomic int32_t linux_home_deferred_native_scheduled = 0;
static _Atomic int32_t linux_process_exiting = 0;
static pthread_key_t linux_deferred_tls_key;
static pthread_once_t linux_deferred_tls_once = PTHREAD_ONCE_INIT;

static void linux_waker_deferred_dispose(void *raw);
static void linux_drain_deferred_native_releases(void);
static void linux_defer_native_release(void *ptr, size_t gtype, void *free_fn,
                                       uint8_t kind);

static pthread_t linux_home_thread;
static int linux_home_thread_set = 0;

__attribute__((constructor)) static void linux_init_home_thread(void) {
  linux_home_thread = pthread_self();
  linux_home_thread_set = 1;
}

static inline int linux_is_home_thread_tls(linux_gil_tls_t *t) {
  if (__builtin_expect(t->is_home == 0, 0)) {
    if (!linux_home_thread_set) {
      return 0;
    }
    t->is_home = pthread_equal(pthread_self(), linux_home_thread) ? 1 : -1;
  }
  return t->is_home > 0;
}

static inline int linux_is_home_thread(void) {
  return linux_is_home_thread_tls(&linux_gil_tls);
}

static inline void linux_gil_lock_raw(void) {
  if (__builtin_expect(pthread_mutex_trylock(&linux_gil) != 0, 0)) {
    atomic_fetch_add_explicit(&linux_gil_waiters, 1, memory_order_relaxed);
    pthread_mutex_lock(&linux_gil);
    atomic_fetch_sub_explicit(&linux_gil_waiters, 1, memory_order_relaxed);
  }
}

#define LINUX_GIL_HELD_TLS(t) ((t)->depth > 0 || (t)->base != 0)
#define LINUX_GIL_HELD() LINUX_GIL_HELD_TLS(&linux_gil_tls)

static inline void linux_gil_maybe_drop_tls(linux_gil_tls_t *t) {
  if (t->base &&
      atomic_load_explicit(&linux_gil_sources, memory_order_acquire) <= 0 &&
      atomic_load_explicit(&linux_gil_foreign_active, memory_order_acquire) <=
          0) {
    t->base = 0;
    if (t->depth == 0) {
      pthread_mutex_unlock(&linux_gil);
    }
  }
}

void linux_gil_source_acquire(void) {
  linux_gil_tls_t *t = &linux_gil_tls;
  atomic_fetch_add_explicit(&linux_gil_sources, 1, memory_order_acq_rel);
  if (!t->foreign && !t->base && linux_is_home_thread_tls(t)) {
    if (!LINUX_GIL_HELD_TLS(t)) {
      linux_gil_lock_raw();
    }
    t->base = 1;
  }
}

void linux_gil_source_release(void) {
  atomic_fetch_sub_explicit(&linux_gil_sources, 1, memory_order_acq_rel);
  linux_gil_maybe_drop_tls(&linux_gil_tls);
}

MOONBIT_FFI_EXPORT int64_t linux_gil_source_count(void) {
  return atomic_load_explicit(&linux_gil_sources, memory_order_acquire);
}

/* --- MainOnly affinity (mbt-objc2 0.9.1 alignment) ------------------------
 * MainOnly callbacks (MainLoopWaker, linux_idle_add / linux_timeout_add on the
 * GLib default main context) do NOT register a GIL source: they always fire
 * on the thread iterating the default GMainContext, which GTK requires to be
 * the home thread. If one ever fires on a foreign thread while no GIL source
 * is live (the home thread may be running MoonBit unlocked), that is an
 * affinity violation: it is counted, and aborts with LINUX_AFFINITY_ABORT=1.
 * With a live source (e.g. MoonBit drives the loop from a spawned thread) the
 * regular GIL protocol already serializes it, so it is not a violation. */
static _Atomic int64_t linux_affinity_violations_n = 0;
static _Atomic int32_t linux_affinity_abort_state = -1;

static void linux_main_only_check(const char *what) {
  if (__builtin_expect(linux_is_home_thread(), 1)) {
    return;
  }
  if (atomic_load_explicit(&linux_gil_sources, memory_order_acquire) > 0) {
    return;
  }
  atomic_fetch_add_explicit(&linux_affinity_violations_n, 1,
                            memory_order_relaxed);
  int32_t st = atomic_load_explicit(&linux_affinity_abort_state,
                                    memory_order_relaxed);
  if (st < 0) {
    const char *env = getenv("LINUX_AFFINITY_ABORT");
    st = (env != NULL && env[0] == '1' && env[1] == '\0') ? 1 : 0;
    atomic_store_explicit(&linux_affinity_abort_state, st,
                          memory_order_relaxed);
  }
  if (st) {
    fprintf(stderr,
            "mbt-linux: fatal: MainOnly callback (%s) fired off the home "
            "thread with no GIL source (LINUX_AFFINITY_ABORT=1). Iterate the "
            "default GMainContext on the main thread.\n",
            what);
    fflush(stderr);
    abort();
  }
}

MOONBIT_FFI_EXPORT int64_t linux_affinity_violations(void) {
  return atomic_load_explicit(&linux_affinity_violations_n,
                              memory_order_acquire);
}

int32_t linux_gil_release(void) {
  linux_gil_tls_t *t = &linux_gil_tls;
  if (!LINUX_GIL_HELD_TLS(t)) {
    linux_drain_deferred_native_releases();
    return 0;
  }
  int32_t token = (t->depth << 1) | (t->base ? 1 : 0);
  t->depth = 0;
  t->base = 0;
  pthread_mutex_unlock(&linux_gil);
  linux_drain_deferred_native_releases();
  return token;
}

int32_t linux_gil_leaf_release(void) {
  linux_gil_tls_t *t = &linux_gil_tls;
  if (!LINUX_GIL_HELD_TLS(t)) {
    linux_drain_deferred_native_releases();
    return 0;
  }
  if (__builtin_expect(
          atomic_load_explicit(&linux_gil_waiters, memory_order_relaxed) == 0 &&
              linux_deferred_native_tls.len < LINUX_DEFERRED_NATIVE_INLINE,
          1)) {
    return 0;
  }
  int32_t token = (t->depth << 1) | (t->base ? 1 : 0);
  t->depth = 0;
  t->base = 0;
  pthread_mutex_unlock(&linux_gil);
  linux_drain_deferred_native_releases();
  return token;
}

void linux_gil_restore(int32_t token) {
  if (token <= 0) {
    return;
  }
  linux_gil_tls_t *t = &linux_gil_tls;
  if (!LINUX_GIL_HELD_TLS(t)) {
    linux_gil_lock_raw();
  }
  t->depth = token >> 1;
  if (token & 1) {
    t->base = 1;
  }
  linux_gil_maybe_drop_tls(t);
}

void linux_gil_restore_ptr(int32_t *token) {
  int32_t tok = *token;
  if (tok > 0) {
    linux_gil_restore(tok);
  }
}

static _Atomic int32_t linux_abort_on_rt_gil_state = -1;

static inline int linux_should_abort_on_rt_gil(void) {
  int32_t st = atomic_load_explicit(&linux_abort_on_rt_gil_state,
                                    memory_order_relaxed);
  if (__builtin_expect(st < 0, 0)) {
    const char *env = getenv("LINUX_ABORT_ON_RT_GIL");
    st = (env != NULL && env[0] == '1' && env[1] == '\0') ? 1 : 0;
    atomic_store_explicit(&linux_abort_on_rt_gil_state, st,
                          memory_order_relaxed);
  }
  return st != 0;
}

MOONBIT_FFI_EXPORT int32_t linux_is_realtime_thread(void) {
#if defined(__linux__)
  int policy = sched_getscheduler(0);
  if (policy >= 0) {
#ifdef SCHED_RESET_ON_FORK
    policy &= ~SCHED_RESET_ON_FORK;
#endif
    if (policy == SCHED_FIFO || policy == SCHED_RR
#ifdef SCHED_DEADLINE
        || policy == SCHED_DEADLINE
#endif
    ) {
      return 1;
    }
    return 0;
  }
#endif
#if defined(SCHED_FIFO) && defined(SCHED_RR)
  int ppolicy = 0;
  struct sched_param sp;
  if (pthread_getschedparam(pthread_self(), &ppolicy, &sp) == 0) {
    return (ppolicy == SCHED_FIFO || ppolicy == SCHED_RR) ? 1 : 0;
  }
#endif
  return 0;
}

int32_t linux_gil_enter(void) {
  linux_gil_tls_t *t = &linux_gil_tls;
  if (LINUX_GIL_HELD_TLS(t)) {
    t->depth += 1;
    return 0;
  }
  if (__builtin_expect(linux_should_abort_on_rt_gil(), 0) &&
      linux_is_realtime_thread()) {
    fprintf(stderr,
            "mbt-linux: fatal: real-time thread (SCHED_FIFO/SCHED_RR) attempted "
            "to enter MoonBit GIL (LINUX_ABORT_ON_RT_GIL=1). Use lock-free "
            "ring buffers / AsyncStream instead of calling MoonBit from RT "
            "audio/GStreamer callbacks.\n");
    fflush(stderr);
    abort();
  }
  int is_home = linux_is_home_thread_tls(t);
  if (is_home &&
      atomic_load_explicit(&linux_gil_sources, memory_order_acquire) <= 0 &&
      atomic_load_explicit(&linux_gil_foreign_active, memory_order_acquire) <=
          0) {
    return 2; /* single-threaded fast path */
  }
  if (!is_home) {
    atomic_fetch_add_explicit(&linux_gil_foreign_active, 1,
                              memory_order_acq_rel);
  }
  linux_gil_lock_raw();
  t->depth = 1;
  if (!is_home) {
    t->foreign += 1;
  }
  return 1;
}

void linux_gil_exit(int32_t acquired) {
  if (acquired == 2) {
    linux_drain_deferred_native_releases();
    return;
  }
  linux_gil_tls_t *t = &linux_gil_tls;
  int drop_foreign = 0;
  if (acquired == 1 && !linux_is_home_thread_tls(t) && t->foreign > 0) {
    t->foreign -= 1;
    drop_foreign = 1;
  }
  int unlocked = 0;
  if (t->depth > 0) {
    t->depth -= 1;
    if (!LINUX_GIL_HELD_TLS(t)) {
      pthread_mutex_unlock(&linux_gil);
      unlocked = 1;
    }
  }
  if (drop_foreign) {
    atomic_fetch_sub_explicit(&linux_gil_foreign_active, 1,
                              memory_order_acq_rel);
  }
  linux_gil_maybe_drop_tls(t);
  if (unlocked || !LINUX_GIL_HELD_TLS(t)) {
    linux_drain_deferred_native_releases();
  }
}

void linux_gil_exit_ptr(int32_t *acquired) {
  int32_t acq = *acquired;
  if (acq != 2) {
    linux_gil_exit(acq);
  } else if (linux_deferred_native_tls.len > 0) {
    linux_drain_deferred_native_releases();
  }
}

/* --- Deferred MoonBit decref from foreign threads -----------------------
 * MoonBit's RC (and its cycle collector) is single-threaded. A GObject
 * destroyed on a worker thread (GTask pool, GDBus) may release a closure that
 * MoonBit owns; hand the decref to the home thread through a GLib idle. */
static pthread_mutex_t linux_deferred_mu = PTHREAD_MUTEX_INITIALIZER;
static void **linux_deferred_ptrs = NULL;
static size_t linux_deferred_len = 0;
static size_t linux_deferred_cap = 0;
static _Atomic size_t linux_deferred_pending = 0;

static void linux_drain_deferred(void) {
  LINUX_GIL_HOLD_SCOPE;
  if (!linux_is_home_thread()) {
    return;
  }
  for (;;) {
    void **batch = NULL;
    size_t n = 0;
    pthread_mutex_lock(&linux_deferred_mu);
    if (linux_deferred_len > 0) {
      n = linux_deferred_len;
      batch = (void **)malloc(n * sizeof(void *));
      if (batch != NULL) {
        memcpy(batch, linux_deferred_ptrs, n * sizeof(void *));
        linux_deferred_len = 0;
        atomic_store_explicit(&linux_deferred_pending, 0, memory_order_release);
      }
    }
    pthread_mutex_unlock(&linux_deferred_mu);
    if (batch == NULL || n == 0) {
      free(batch);
      break;
    }
    for (size_t i = 0; i < n; i++) {
      if (batch[i] != NULL) {
        moonbit_decref(batch[i]);
      }
    }
    free(batch);
  }
}

static int linux_drain_deferred_idle(void *data) {
  (void)data;
  linux_drain_deferred();
  return 0;
}

static inline void linux_maybe_drain_deferred(void) {
  if (atomic_load_explicit(&linux_deferred_pending, memory_order_acquire) != 0 &&
      linux_is_home_thread()) {
    linux_drain_deferred();
  }
}

void linux_release_mbt_ptr(void *p) {
  if (p == NULL) {
    return;
  }
  if (linux_is_home_thread()) {
    LINUX_GIL_HOLD_SCOPE;
    linux_maybe_drain_deferred();
    moonbit_decref(p);
    return;
  }
  int need_schedule = 0;
  pthread_mutex_lock(&linux_deferred_mu);
  if (linux_deferred_len == linux_deferred_cap) {
    size_t next_cap = linux_deferred_cap == 0 ? 16 : linux_deferred_cap * 2;
    void **next = (void **)realloc(linux_deferred_ptrs, next_cap * sizeof(void *));
    if (next != NULL) {
      linux_deferred_ptrs = next;
      linux_deferred_cap = next_cap;
    }
  }
  if (linux_deferred_len < linux_deferred_cap) {
    need_schedule = (linux_deferred_len == 0);
    linux_deferred_ptrs[linux_deferred_len++] = p;
    atomic_store_explicit(&linux_deferred_pending, linux_deferred_len,
                          memory_order_release);
  }
  pthread_mutex_unlock(&linux_deferred_mu);
  if (need_schedule) {
    g_idle_add_full(LINUX_G_PRIORITY_HIGH, linux_drain_deferred_idle, NULL, NULL);
  }
}

/* --- Misc ABI ----------------------------------------------------------- */
MOONBIT_FFI_EXPORT int32_t linux_is_null(void *p) { return p == NULL ? 1 : 0; }

/* Calls the optimizer cannot remove: keeps MoonBit values alive until the
 * foreign call that used their raw address has returned. Typed aliases avoid
 * -Wincompatible-pointer-types when multiple extern "C" signatures share
 * a generated C translation unit. */
__attribute__((noinline)) MOONBIT_FFI_EXPORT void linux_keep_alive(void *p) {
  __asm__ __volatile__("" : : "r"(p) : "memory");
}

__attribute__((noinline)) MOONBIT_FFI_EXPORT void linux_keep_alive_str(void *p) {
  __asm__ __volatile__("" : : "r"(p) : "memory");
}

__attribute__((noinline)) MOONBIT_FFI_EXPORT void linux_keep_alive_strv(void *p) {
  __asm__ __volatile__("" : : "r"(p) : "memory");
}

__attribute__((noinline)) MOONBIT_FFI_EXPORT void linux_keep_alive_bytes(void *p) {
  __asm__ __volatile__("" : : "r"(p) : "memory");
}

/* --- Same-thread deferred native release queue -------------------------- */
static void linux_exec_deferred_rel_item(linux_deferred_rel_item_t item) {
  if (item.ptr == NULL) {
    return;
  }
  switch (item.kind) {
    case LINUX_DEFER_REL_BOXED:
      if (item.free_fn != NULL) {
        ((void (*)(void *))item.free_fn)(item.ptr);
      } else if (item.gtype != 0) {
        g_boxed_free(item.gtype, item.ptr);
      }
      break;
    case LINUX_DEFER_REL_WAKER:
      linux_waker_deferred_dispose(item.ptr);
      break;
    default:
      g_object_unref(item.ptr);
      break;
  }
}

#define LINUX_DEFERRED_MAX_DRAIN_DEPTH 16

static void linux_drain_deferred_native_releases_q(
    linux_deferred_native_tls_t *q) {
  if (__builtin_expect(
          q == NULL || q->len == 0 ||
              q->drain_depth >= LINUX_DEFERRED_MAX_DRAIN_DEPTH,
          1)) {
    return;
  }
  if (LINUX_GIL_HELD()) {
    return;
  }
  q->drain_depth += 1;
  for (;;) {
    size_t n = q->len;
    if (n == 0) {
      break;
    }
    linux_deferred_rel_item_t stack_batch[LINUX_DEFERRED_NATIVE_INLINE];
    linux_deferred_rel_item_t *batch = stack_batch;
    int heap_owned = 0;
    if (q->heap_buf != NULL) {
      batch = q->heap_buf;
      q->heap_buf = NULL;
      q->heap_cap = 0;
      heap_owned = 1;
    } else {
      memcpy(stack_batch, q->inline_buf, n * sizeof(linux_deferred_rel_item_t));
    }
    q->len = 0;
    for (size_t i = 0; i < n; i++) {
      linux_exec_deferred_rel_item(batch[i]);
    }
    if (heap_owned) {
      free(batch);
    }
  }
  if (q->drain_depth == 1 && q->heap_buf != NULL) {
    free(q->heap_buf);
    q->heap_buf = NULL;
    q->heap_cap = 0;
  }
  q->drain_depth -= 1;
}

void linux_drain_deferred_for_object(void *obj) {
  if (obj == NULL || LINUX_GIL_HELD()) {
    return;
  }
  linux_deferred_native_tls_t *q = &linux_deferred_native_tls;
  if (q->len == 0) {
    return;
  }
  size_t matches = 0;
  linux_deferred_rel_item_t *buf =
      q->heap_buf != NULL ? q->heap_buf : q->inline_buf;
  size_t w = 0;
  for (size_t i = 0; i < q->len; i++) {
    if (buf[i].kind == LINUX_DEFER_REL_GOBJECT && buf[i].ptr == obj) {
      matches++;
    } else {
      if (w != i) {
        buf[w] = buf[i];
      }
      w++;
    }
  }
  q->len = w;
  for (size_t i = 0; i < matches; i++) {
    g_object_unref(obj);
  }
}

static void linux_drain_deferred_native_releases(void) {
  linux_drain_deferred_native_releases_q(&linux_deferred_native_tls);
}

static void linux_deferred_tls_destructor(void *val) {
  linux_deferred_native_tls_t *q = (linux_deferred_native_tls_t *)val;
  if (q != NULL) {
    q->tls_registered = 0;
    linux_drain_deferred_native_releases_q(q);
  }
}

static void linux_deferred_tls_key_init(void) {
  pthread_key_create(&linux_deferred_tls_key, linux_deferred_tls_destructor);
}

static int linux_drain_deferred_native_idle(void *data) {
  (void)data;
  atomic_store_explicit(&linux_home_deferred_native_scheduled, 0,
                        memory_order_release);
  LINUX_GIL_RELEASE_SCOPE;
  linux_drain_deferred_native_releases();
  return 0; /* G_SOURCE_REMOVE */
}

static void linux_defer_native_release(void *ptr, size_t gtype, void *free_fn,
                                       uint8_t kind) {
  if (ptr == NULL) {
    return;
  }
  linux_deferred_rel_item_t item = {ptr, gtype, free_fn, kind};
  linux_deferred_native_tls_t *q = &linux_deferred_native_tls;
  if (q->heap_buf == NULL && q->len < LINUX_DEFERRED_NATIVE_INLINE) {
    q->inline_buf[q->len++] = item;
  } else {
    if (q->heap_buf == NULL) {
      size_t cap = LINUX_DEFERRED_NATIVE_INLINE * 2;
      linux_deferred_rel_item_t *buf = (linux_deferred_rel_item_t *)malloc(
          cap * sizeof(linux_deferred_rel_item_t));
      if (buf == NULL) {
        return;
      }
      memcpy(buf, q->inline_buf, q->len * sizeof(linux_deferred_rel_item_t));
      q->heap_buf = buf;
      q->heap_cap = cap;
    } else if (q->len == q->heap_cap) {
      size_t next_cap = q->heap_cap * 2;
      linux_deferred_rel_item_t *next = (linux_deferred_rel_item_t *)realloc(
          q->heap_buf, next_cap * sizeof(linux_deferred_rel_item_t));
      if (next == NULL) {
        return;
      }
      q->heap_buf = next;
      q->heap_cap = next_cap;
    }
    q->heap_buf[q->len++] = item;
  }
  if (!linux_is_home_thread()) {
    if (!q->tls_registered) {
      pthread_once(&linux_deferred_tls_once, linux_deferred_tls_key_init);
      pthread_setspecific(linux_deferred_tls_key, q);
      q->tls_registered = 1;
    }
  } else if (atomic_load_explicit(&linux_process_exiting,
                                  memory_order_acquire) == 0 &&
             atomic_exchange_explicit(&linux_home_deferred_native_scheduled, 1,
                                      memory_order_acq_rel) == 0) {
    if (g_idle_add_full(LINUX_G_PRIORITY_HIGH, linux_drain_deferred_native_idle,
                        NULL, NULL) == 0) {
      atomic_store_explicit(&linux_home_deferred_native_scheduled, 0,
                            memory_order_release);
    }
  }
}

static inline void linux_release_gobject_gil_safe(void *obj) {
  if (obj == NULL) {
    return;
  }
  if (LINUX_GIL_HELD()) {
    linux_defer_native_release(obj, 0, NULL, LINUX_DEFER_REL_GOBJECT);
  } else {
    g_object_unref(obj);
  }
}

void linux_drain_deferred_releases(void) {
  if (linux_deferred_native_tls.len > 0) {
    LINUX_GIL_RELEASE_SCOPE;
    linux_drain_deferred_native_releases();
  }
  linux_maybe_drain_deferred();
  if (linux_deferred_native_tls.len > 0) {
    LINUX_GIL_RELEASE_SCOPE;
    linux_drain_deferred_native_releases();
  }
}

__attribute__((destructor)) static void linux_runtime_fini_deferred(void) {
  atomic_store_explicit(&linux_process_exiting, 1, memory_order_release);
  linux_drain_deferred_releases();
}

/* --- GObject handles ---------------------------------------------------- */
typedef struct {
  void *obj;
} linux_gobject_t;

static void linux_gobject_finalize(void *p) {
  linux_gobject_t *o = (linux_gobject_t *)p;
  if (o->obj != NULL) {
    void *x = o->obj;
    o->obj = NULL;
    atomic_fetch_sub(&linux_live_gobjects_n, 1);
    /* Never release GIL or synchronously call g_object_unref inside a GC
     * finalizer; enqueue onto this thread's deferred release queue so
     * GTK4/GDK/Cairo/Pango thread affinity is preserved and re-entrant
     * dispose/weak_notify callbacks run safely at the next safepoint. */
    linux_defer_native_release(x, 0, NULL, LINUX_DEFER_REL_GOBJECT);
  }
}

static void *linux_make_gobject(void *obj) {
  LINUX_GIL_HOLD_SCOPE;
  linux_maybe_drain_deferred();
  linux_gobject_t *o = (linux_gobject_t *)moonbit_make_external_object(
      linux_gobject_finalize, sizeof(linux_gobject_t));
  o->obj = obj;
  atomic_fetch_add(&linux_live_gobjects_n, 1);
  return o;
}

MOONBIT_FFI_EXPORT void *linux_wrap_gobject_full(void *obj) {
  if (obj == NULL) {
    return NULL;
  }
  if (g_object_is_floating(obj)) {
    g_object_ref_sink(obj);
  }
  return linux_make_gobject(obj);
}

MOONBIT_FFI_EXPORT void *linux_wrap_gobject_none(void *obj) {
  if (obj == NULL) {
    return NULL;
  }
  g_object_ref_sink(obj);
  return linux_make_gobject(obj);
}

/* Wrap a borrowed object with a plain g_object_ref (never sinks a floating
 * reference): used for SubclassBuilder / GtkWidget vfunc hooks that run while
 * a GInitiallyUnowned widget may still have a floating reference. */
MOONBIT_FFI_EXPORT void *linux_wrap_gobject_nosink(void *obj) {
  if (obj == NULL) {
    return NULL;
  }
  g_object_ref(obj);
  return linux_make_gobject(obj);
}

MOONBIT_FFI_EXPORT void *linux_wrap_gobject_nosink_addr(uint64_t addr) {
  return linux_wrap_gobject_nosink((void *)(uintptr_t)addr);
}

uint32_t g_quark_from_string(const char *string);
MOONBIT_FFI_EXPORT uint32_t linux_quark_from_string(moonbit_string_t s) {
  LINUX_STR_TMP(u, s);
  return u != NULL ? g_quark_from_string(u) : 0;
}

MOONBIT_FFI_EXPORT void linux_exit_process(int32_t code) { exit(code); }

#undef linux_unwrap_gobject
MOONBIT_FFI_EXPORT void *linux_unwrap_gobject(void *wrapped) {
  return linux_unwrap_gobject_inline(wrapped);
}
#define linux_unwrap_gobject(w) linux_unwrap_gobject_inline(w)

static void *linux_null_gobject_handle = NULL;

MOONBIT_FFI_EXPORT void *linux_null_gobject(void) {
  if (linux_null_gobject_handle == NULL) {
    linux_gobject_t *o = (linux_gobject_t *)moonbit_make_external_object(
        linux_gobject_finalize, sizeof(linux_gobject_t));
    o->obj = NULL;
    linux_null_gobject_handle = o;
  }
  moonbit_incref(linux_null_gobject_handle);
  return linux_null_gobject_handle;
}

MOONBIT_FFI_EXPORT void *linux_assume_handle(void *p) { return p; }

MOONBIT_FFI_EXPORT void *linux_clone_handle(void *p) {
  if (p != NULL) {
    moonbit_incref(p);
  }
  return p;
}

MOONBIT_FFI_EXPORT int32_t linux_gobject_ref_count(void *wrapped) {
  linux_drain_deferred_releases();
  void *o = linux_unwrap_gobject(wrapped);
  if (o == NULL) {
    return 0;
  }
  /* GObject { GTypeInstance g_type_instance; guint ref_count; ... } */
  const _Atomic unsigned *rc_ptr =
      (const _Atomic unsigned *)((const char *)o + sizeof(void *));
  return (int32_t)atomic_load_explicit(rc_ptr, memory_order_acquire);
}

MOONBIT_FFI_EXPORT int32_t linux_gobject_is_floating(void *wrapped) {
  void *o = linux_unwrap_gobject(wrapped);
  return o != NULL && g_object_is_floating(o);
}

MOONBIT_FFI_EXPORT uint64_t linux_gobject_addr(void *wrapped) {
  return (uint64_t)(uintptr_t)linux_unwrap_gobject(wrapped);
}

/* --- Boxed values ------------------------------------------------------- */
typedef struct {
  void *ptr;
  size_t gtype;
  void *free_fn;
} linux_boxed_t;

static void linux_boxed_finalize(void *p) {
  linux_boxed_t *b = (linux_boxed_t *)p;
  if (b->ptr != NULL) {
    void *x = b->ptr;
    size_t gt = b->gtype;
    void *free_fn = b->free_fn;
    b->ptr = NULL;
    atomic_fetch_sub(&linux_live_boxed_n, 1);
    linux_defer_native_release(x, gt, free_fn, LINUX_DEFER_REL_BOXED);
  }
}

MOONBIT_FFI_EXPORT void *linux_wrap_boxed(void *ptr, size_t gtype,
                                          void *copy_fn, void *free_fn,
                                          int32_t transfer_full) {
  if (ptr == NULL) {
    return NULL;
  }
  void *own = ptr;
  if (!transfer_full) {
    if (copy_fn != NULL) {
      own = ((void *(*)(void *))copy_fn)(ptr);
    } else if (gtype != 0) {
      own = g_boxed_copy(gtype, ptr);
    } else {
      return NULL;
    }
    if (own == NULL) {
      return NULL;
    }
  }
  LINUX_GIL_HOLD_SCOPE;
  linux_maybe_drain_deferred();
  linux_boxed_t *b = (linux_boxed_t *)moonbit_make_external_object(
      linux_boxed_finalize, sizeof(linux_boxed_t));
  b->ptr = own;
  b->gtype = gtype;
  b->free_fn = free_fn;
  atomic_fetch_add(&linux_live_boxed_n, 1);
  return b;
}

MOONBIT_FFI_EXPORT void *linux_unwrap_boxed(void *wrapped) {
  if (wrapped == NULL) {
    return NULL;
  }
  return ((linux_boxed_t *)wrapped)->ptr;
}

MOONBIT_FFI_EXPORT uint64_t linux_boxed_addr(void *wrapped) {
  return (uint64_t)(uintptr_t)linux_unwrap_boxed(wrapped);
}

void *linux_wrap_boxed_addr(uint64_t addr, size_t gtype, void *copy_fn,
                            void *free_fn, int32_t transfer_full) {
  return linux_wrap_boxed((void *)(uintptr_t)addr, gtype, copy_fn, free_fn,
                          transfer_full);
}

MOONBIT_FFI_EXPORT void *linux_wrap_boxed_gtype_addr(uint64_t addr,
                                                     uint64_t gtype,
                                                     int32_t transfer_full) {
  return linux_wrap_boxed((void *)(uintptr_t)addr, (size_t)gtype, NULL, NULL,
                          transfer_full);
}

MOONBIT_FFI_EXPORT void *linux_wrap_variant_addr(uint64_t addr,
                                                 int32_t transfer_full) {
  return linux_wrap_boxed((void *)(uintptr_t)addr, 0,
                          (void *)g_variant_ref_sink, (void *)g_variant_unref,
                          transfer_full);
}

MOONBIT_FFI_EXPORT moonbit_string_t linux_take_utf8_addr(uint64_t addr,
                                                         int32_t free_after) {
  return linux_utf8_to_string((const char *)(uintptr_t)addr, free_after);
}

MOONBIT_FFI_EXPORT void *linux_take_strv_addr(uint64_t addr,
                                              int32_t transfer_mode) {
  return linux_strv_to_mbt((char **)(uintptr_t)addr, transfer_mode);
}

void *linux_boxed_alloc0(size_t size) {
  return g_malloc0(size > 0 ? size : 1);
}

void linux_boxed_free_gfree(void *ptr) {
  g_free(ptr);
}

void linux_disarm_borrowed_boxed(void *wrapped) {
  if (wrapped != NULL) {
    ((linux_boxed_t *)wrapped)->ptr = NULL;
  }
}

char *linux_string_to_gstrdup(moonbit_string_t s) {
  LINUX_STR_TMP(u, s);
  if (u == NULL) return NULL;
  return g_strdup(u);
}

void **linux_pack_gobject_array(void *arr, int32_t transfer_full,
                                size_t *out_len) {
  if (out_len) *out_len = 0;
  if (arr == NULL) return NULL;
  int32_t n = Moonbit_array_length(arr);
  if (out_len) *out_len = (size_t)(n > 0 ? n : 0);
  if (n <= 0) return NULL;
  void **items = (void **)arr;
  void **out = (void **)calloc((size_t)n, sizeof(void *));
  for (int32_t i = 0; i < n; i++) {
    void *raw = linux_unwrap_gobject(items[i]);
    out[i] = (transfer_full && raw != NULL) ? g_object_ref(raw) : raw;
  }
  return out;
}

void *linux_pack_boxed_array(void *arr, size_t elem_size, size_t fixed_count,
                             size_t *out_len) {
  int32_t n = arr != NULL ? Moonbit_array_length(arr) : 0;
  size_t count = fixed_count > 0 ? fixed_count : (size_t)(n > 0 ? n : 0);
  if (out_len) *out_len = count;
  if (count == 0 || elem_size == 0) return NULL;
  uint8_t *buf = (uint8_t *)calloc(count, elem_size);
  void **items = (void **)arr;
  int32_t copy_n = (size_t)n < count ? n : (int32_t)count;
  for (int32_t i = 0; i < copy_n; i++) {
    void *raw = linux_unwrap_boxed(items[i]);
    if (raw != NULL) {
      memcpy(buf + (size_t)i * elem_size, raw, elem_size);
    }
  }
  return buf;
}

void *linux_f32_array_to_mbt(const float *p, size_t n, int32_t transfer_full) {
  if (p == NULL || n == 0 || n > (size_t)INT32_MAX) {
    if (transfer_full && p != NULL) g_free((void *)p);
    return moonbit_make_float_array_raw(0);
  }
  float *out = moonbit_make_float_array_raw((int32_t)n);
  memcpy(out, p, n * sizeof(float));
  if (transfer_full) g_free((void *)p);
  return out;
}

void *linux_gtype_array_to_mbt(const size_t *p, size_t n,
                               int32_t transfer_full) {
  if (p == NULL || n == 0 || n > (size_t)INT32_MAX) {
    if (transfer_full && p != NULL) g_free((void *)p);
    return moonbit_make_int64_array_raw(0);
  }
  uint64_t *out = (uint64_t *)moonbit_make_int64_array_raw((int32_t)n);
  for (size_t i = 0; i < n; i++) {
    out[i] = (uint64_t)p[i];
  }
  if (transfer_full) g_free((void *)p);
  return out;
}

void *linux_strv_n_to_mbt(const char *const *p, size_t n,
                          int32_t transfer_mode) {
  if (p == NULL || n == 0 || n > (size_t)INT32_MAX) {
    if (p != NULL) {
      if (transfer_mode == 2) g_strfreev((char **)p);
      else if (transfer_mode == 1) g_free((void *)p);
    }
    return moonbit_make_ref_array_raw(0);
  }
  void **arr = moonbit_make_ref_array_raw((int32_t)n);
  for (size_t i = 0; i < n; i++) {
    arr[i] = linux_utf8_to_string_nonnull(p[i], 0);
  }
  if (transfer_mode == 2) g_strfreev((char **)p);
  else if (transfer_mode == 1) g_free((void *)p);
  return arr;
}

MOONBIT_FFI_EXPORT int32_t linux_boxed_is_a(void *wrapped, uint64_t type) {
  void *b = linux_unwrap_boxed(wrapped);
  if (b == NULL || type == 0) return 0;
  return g_type_check_instance_is_a(b, (linux_gtype_t)type) ? 1 : 0;
}

static void *linux_null_boxed_handle = NULL;

MOONBIT_FFI_EXPORT void *linux_null_boxed(void) {
  if (linux_null_boxed_handle == NULL) {
    linux_boxed_t *b = (linux_boxed_t *)moonbit_make_external_object(
        linux_boxed_finalize, sizeof(linux_boxed_t));
    b->ptr = NULL;
    b->gtype = 0;
    b->free_fn = NULL;
    linux_null_boxed_handle = b;
  }
  moonbit_incref(linux_null_boxed_handle);
  return linux_null_boxed_handle;
}

/* --- Weak references ---------------------------------------------------- */
typedef struct {
  void *weak; /* heap GWeakRef (8 bytes) */
} linux_weak_t;

static void linux_weak_finalize(void *p) {
  linux_weak_t *w = (linux_weak_t *)p;
  if (w->weak != NULL) {
    void *x = w->weak;
    w->weak = NULL;
    g_weak_ref_clear(x);
    free(x);
  }
}

MOONBIT_FFI_EXPORT void *linux_weak_new(void *wrapped) {
  void *obj = linux_unwrap_gobject(wrapped);
  void *slot = calloc(1, sizeof(void *) * 2);
  {
    LINUX_GIL_LEAF_SCOPE;
    g_weak_ref_init(slot, obj);
  }
  LINUX_GIL_HOLD_SCOPE;
  linux_weak_t *w = (linux_weak_t *)moonbit_make_external_object(
      linux_weak_finalize, sizeof(linux_weak_t));
  w->weak = slot;
  return w;
}

/* A new strong handle, or NULL when the object is gone. */
MOONBIT_FFI_EXPORT void *linux_weak_get(void *weak) {
  linux_drain_deferred_releases();
  linux_weak_t *w = (linux_weak_t *)weak;
  if (w == NULL || w->weak == NULL) {
    return NULL;
  }
  void *slot = w->weak;
  void *obj;
  {
    LINUX_GIL_LEAF_SCOPE;
    obj = g_weak_ref_get(slot); /* +1 */
  }
  return linux_wrap_gobject_full(obj);
}

/* --- Strings ------------------------------------------------------------ */
static moonbit_bytes_t linux_null_bytes_obj = NULL;

MOONBIT_FFI_EXPORT moonbit_bytes_t linux_null_bytes(void) {
  if (linux_null_bytes_obj == NULL) {
    linux_null_bytes_obj = moonbit_make_bytes_raw(1);
    linux_null_bytes_obj[0] = 0;
  }
  moonbit_incref(linux_null_bytes_obj);
  return linux_null_bytes_obj;
}

const void *linux_bytes_ptr(moonbit_bytes_t b) {
  if (b == NULL || (linux_null_bytes_obj != NULL && b == linux_null_bytes_obj)) {
    return NULL;
  }
  return (const void *)b;
}

size_t linux_bytes_len(moonbit_bytes_t b) {
  if (b == NULL || (linux_null_bytes_obj != NULL && b == linux_null_bytes_obj)) {
    return 0;
  }
  return (size_t)Moonbit_array_length(b);
}

MOONBIT_FFI_EXPORT void *linux_fixed_bytes_ptr(void *arr) { return arr; }

MOONBIT_FFI_EXPORT size_t linux_fixed_bytes_len(void *arr) {
  return arr != NULL ? (size_t)Moonbit_array_length(arr) : 0;
}

static moonbit_string_t linux_null_string_obj = NULL;

MOONBIT_FFI_EXPORT moonbit_string_t linux_null_string(void) {
  if (linux_null_string_obj == NULL) {
    linux_null_string_obj = moonbit_make_string_raw(1);
    linux_null_string_obj[0] = 0xFFFE; /* never appears in GLib text */
  }
  moonbit_incref(linux_null_string_obj);
  return linux_null_string_obj;
}

MOONBIT_FFI_EXPORT int32_t linux_is_null_string(moonbit_string_t s) {
  return s == linux_null_string_obj && s != NULL;
}

/* UTF-16 -> NUL-terminated UTF-8 (into `stack_buf` when it fits, else
 * malloc). Unpaired surrogates become U+FFFD. NULL for the `None` sentinel. */
static char *linux_string_to_utf8_impl(moonbit_string_t s, char *stack_buf,
                                       size_t stack_cap, size_t *len) {
  if (len != NULL) {
    *len = 0;
  }
  if (s == NULL || (linux_null_string_obj != NULL && s == linux_null_string_obj)) {
    return NULL;
  }
  int32_t n = (int32_t)Moonbit_array_length(s);
  size_t nu = (size_t)(n > 0 ? n : 0);
  size_t cap = nu * 3 + 1;
  int speculative_stack = 0;
  char *out;
  if (stack_buf != NULL && cap <= stack_cap) {
    out = stack_buf;
  } else if (stack_buf != NULL && nu + 1 <= stack_cap) {
    /* Pure-ASCII strings up to stack_cap-1 chars fit directly in stack_buf;
     * spill to heap only if a non-ASCII code unit is encountered. */
    out = stack_buf;
    speculative_stack = 1;
  } else {
    out = (char *)malloc(cap);
  }
  if (out == NULL) {
    return NULL;
  }
  size_t o = 0;
  int32_t i = 0;
#if defined(__aarch64__)
  while (i + 16 <= n) {
    uint16x8_t v0 = vld1q_u16(s + i);
    uint16x8_t v1 = vld1q_u16(s + i + 8);
    if (vmaxvq_u16(vorrq_u16(v0, v1)) >= 0x80u) {
      break;
    }
    uint8x16_t packed = vcombine_u8(vmovn_u16(v0), vmovn_u16(v1));
    vst1q_u8((uint8_t *)(out + o), packed);
    o += 16;
    i += 16;
  }
#elif defined(__x86_64__) || defined(__SSE2__)
  const __m128i ascii_mask16 = _mm_set1_epi16((short)0xFF80u);
  while (i + 16 <= n) {
    __m128i v0 = _mm_loadu_si128((const __m128i *)(s + i));
    __m128i v1 = _mm_loadu_si128((const __m128i *)(s + i + 8));
    __m128i hi = _mm_and_si128(_mm_or_si128(v0, v1), ascii_mask16);
    if (_mm_movemask_epi8(_mm_cmpeq_epi16(hi, _mm_setzero_si128())) != 0xFFFF) {
      break;
    }
    _mm_storeu_si128((__m128i *)(out + o), _mm_packus_epi16(v0, v1));
    o += 16;
    i += 16;
  }
#endif
  for (; i < n; i++) {
    uint32_t c = s[i];
    if (c < 0x80) {
      out[o++] = (char)c;
      continue;
    }
    if (speculative_stack) {
      char *heap = (char *)malloc(cap);
      if (heap == NULL) {
        return NULL;
      }
      if (o > 0) {
        memcpy(heap, stack_buf, o);
      }
      out = heap;
      speculative_stack = 0;
    }
    if (c >= 0xD800 && c <= 0xDBFF) {
      if (i + 1 < n && s[i + 1] >= 0xDC00 && s[i + 1] <= 0xDFFF) {
        c = 0x10000 + ((c - 0xD800) << 10) + (uint32_t)(s[i + 1] - 0xDC00);
        i += 1;
      } else {
        c = 0xFFFD;
      }
    } else if (c >= 0xDC00 && c <= 0xDFFF) {
      c = 0xFFFD;
    }
    if (c < 0x800) {
      out[o++] = (char)(0xC0 | (c >> 6));
      out[o++] = (char)(0x80 | (c & 0x3F));
    } else if (c < 0x10000) {
      out[o++] = (char)(0xE0 | (c >> 12));
      out[o++] = (char)(0x80 | ((c >> 6) & 0x3F));
      out[o++] = (char)(0x80 | (c & 0x3F));
    } else {
      out[o++] = (char)(0xF0 | (c >> 18));
      out[o++] = (char)(0x80 | ((c >> 12) & 0x3F));
      out[o++] = (char)(0x80 | ((c >> 6) & 0x3F));
      out[o++] = (char)(0x80 | (c & 0x3F));
    }
  }
  out[o] = 0;
  if (len != NULL) {
    *len = o;
  }
  return out;
}

char *linux_string_to_utf8_buf(moonbit_string_t s, char *stack_buf,
                               size_t stack_cap) {
  return linux_string_to_utf8_impl(s, stack_buf, stack_cap, NULL);
}

char *linux_string_to_utf8(moonbit_string_t s) {
  return linux_string_to_utf8_impl(s, NULL, 0, NULL);
}

/* Decode one UTF-8 scalar at `p` (len bytes left). Returns the number of
 * bytes consumed (>= 1); `*cp` is U+FFFD for malformed input. */
static int linux_utf8_next(const unsigned char *p, size_t left, uint32_t *cp) {
  unsigned char b = p[0];
  if (b < 0x80) {
    *cp = b;
    return 1;
  }
  int need = 0;
  uint32_t c = 0;
  uint32_t min = 0;
  if (b >= 0xC2 && b <= 0xDF) {
    need = 1;
    c = b & 0x1F;
    min = 0x80;
  } else if (b >= 0xE0 && b <= 0xEF) {
    need = 2;
    c = b & 0x0F;
    min = 0x800;
  } else if (b >= 0xF0 && b <= 0xF4) {
    need = 3;
    c = b & 0x07;
    min = 0x10000;
  } else {
    *cp = 0xFFFD;
    return 1;
  }
  if ((size_t)need >= left) {
    *cp = 0xFFFD;
    return 1;
  }
  for (int i = 1; i <= need; i++) {
    if ((p[i] & 0xC0) != 0x80) {
      *cp = 0xFFFD;
      return i;
    }
    c = (c << 6) | (p[i] & 0x3F);
  }
  if (c < min || c > 0x10FFFF || (c >= 0xD800 && c <= 0xDFFF)) {
    *cp = 0xFFFD;
    return need + 1;
  }
  *cp = c;
  return need + 1;
}

static moonbit_string_t linux_utf8_to_string_n(const char *p, size_t len,
                                               int32_t free_after) {
  if (p == NULL) {
    return linux_null_string();
  }
  const unsigned char *u = (const unsigned char *)p;
  /* SIMD 16-byte ASCII check + widening fast path. */
  size_t ascii_prefix = 0;
#if defined(__aarch64__)
  while (ascii_prefix + 16 <= len) {
    uint8x16_t v = vld1q_u8(u + ascii_prefix);
    if (vmaxvq_u8(v) >= 0x80u) {
      break;
    }
    ascii_prefix += 16;
  }
#elif defined(__x86_64__) || defined(__SSE2__)
  while (ascii_prefix + 16 <= len) {
    __m128i v = _mm_loadu_si128((const __m128i *)(u + ascii_prefix));
    if (_mm_movemask_epi8(v) != 0) {
      break;
    }
    ascii_prefix += 16;
  }
#endif
  int pure_ascii = 1;
  for (size_t i = ascii_prefix; i < len; i++) {
    if (u[i] >= 0x80) {
      pure_ascii = 0;
      break;
    }
  }
  if (pure_ascii) {
    moonbit_string_t out = moonbit_make_string_raw((int32_t)len);
    size_t i = 0;
#if defined(__aarch64__)
    for (; i + 16 <= len; i += 16) {
      uint8x16_t v = vld1q_u8(u + i);
      vst1q_u16(out + i, vmovl_u8(vget_low_u8(v)));
      vst1q_u16(out + i + 8, vmovl_high_u8(v));
    }
#elif defined(__x86_64__) || defined(__SSE2__)
    const __m128i z = _mm_setzero_si128();
    for (; i + 16 <= len; i += 16) {
      __m128i v = _mm_loadu_si128((const __m128i *)(u + i));
      _mm_storeu_si128((__m128i *)(out + i), _mm_unpacklo_epi8(v, z));
      _mm_storeu_si128((__m128i *)(out + i + 8), _mm_unpackhi_epi8(v, z));
    }
#endif
    for (; i < len; i++) {
      out[i] = (uint16_t)u[i];
    }
    if (free_after) {
      g_free((void *)p);
    }
    return out;
  }
  /* pass 1: UTF-16 length */
  size_t units = 0;
  for (size_t i = 0; i < len;) {
    uint32_t cp;
    i += (size_t)linux_utf8_next(u + i, len - i, &cp);
    units += cp >= 0x10000 ? 2 : 1;
  }
  moonbit_string_t out = moonbit_make_string_raw((int32_t)units);
  size_t o = 0;
  for (size_t i = 0; i < len;) {
    uint32_t cp;
    i += (size_t)linux_utf8_next(u + i, len - i, &cp);
    if (cp >= 0x10000) {
      cp -= 0x10000;
      out[o++] = (uint16_t)(0xD800 + (cp >> 10));
      out[o++] = (uint16_t)(0xDC00 + (cp & 0x3FF));
    } else {
      out[o++] = (uint16_t)cp;
    }
  }
  if (free_after) {
    g_free((void *)p);
  }
  return out;
}

MOONBIT_FFI_EXPORT moonbit_string_t linux_utf8_to_string(const char *p,
                                                         int32_t free_after) {
  if (p == NULL) {
    return linux_null_string();
  }
  return linux_utf8_to_string_n(p, strlen(p), free_after);
}

MOONBIT_FFI_EXPORT moonbit_string_t linux_utf8_to_string_nonnull(
    const char *p, int32_t free_after) {
  if (p == NULL) {
    return moonbit_make_string_raw(0);
  }
  return linux_utf8_to_string(p, free_after);
}

/* --- GError ------------------------------------------------------------- */
typedef struct {
  uint32_t domain;
  int32_t code;
  char *message;
} linux_gerror_layout;

static _Thread_local struct {
  int pending;
  uint32_t domain;
  int32_t code;
  char *message;
  char *domain_name;
} linux_gerr;

MOONBIT_FFI_EXPORT void linux_gerror_clear(void) {
  free(linux_gerr.message);
  free(linux_gerr.domain_name);
  memset(&linux_gerr, 0, sizeof(linux_gerr));
}

/* Takes ownership of `gerror` (g_error_free). Call with NULL when the callee
 * did not fail: it clears nothing, so a pending error is never overwritten by
 * a later success. */
MOONBIT_FFI_EXPORT void linux_stash_gerror(void *gerror) {
  if (gerror == NULL) {
    return;
  }
  linux_gerror_layout *e = (linux_gerror_layout *)gerror;
  linux_gerror_clear();
  linux_gerr.pending = 1;
  linux_gerr.domain = e->domain;
  linux_gerr.code = e->code;
  linux_gerr.message = strdup(e->message != NULL ? e->message : "");
  const char *dn = g_quark_to_string(e->domain);
  linux_gerr.domain_name = strdup(dn != NULL ? dn : "");
  g_error_free(gerror);
}

MOONBIT_FFI_EXPORT int32_t linux_gerror_pending(void) {
  return linux_gerr.pending;
}
MOONBIT_FFI_EXPORT uint32_t linux_gerror_domain(void) {
  return linux_gerr.domain;
}
MOONBIT_FFI_EXPORT int32_t linux_gerror_code(void) { return linux_gerr.code; }
MOONBIT_FFI_EXPORT moonbit_string_t linux_gerror_message(void) {
  moonbit_string_t s = linux_utf8_to_string(linux_gerr.message, 0);
  if (linux_is_null_string(s)) {
    moonbit_decref(s);
    return moonbit_make_string_raw(0);
  }
  return s;
}
MOONBIT_FFI_EXPORT moonbit_string_t linux_gerror_domain_name(void) {
  moonbit_string_t s = linux_utf8_to_string(linux_gerr.domain_name, 0);
  if (linux_is_null_string(s)) {
    moonbit_decref(s);
    return moonbit_make_string_raw(0);
  }
  return s;
}

/* --- Signals, closures, sources ---------------------------------------- */
typedef struct linux_weak_watch {
  void *source_key;    /* lookup key only; never dereferenced */
  void *source_weak[2]; /* embedded GWeakRef */
  void *target_weak[2]; /* embedded GWeakRef */
  unsigned long handler_id;
  _Atomic int32_t refs;
  int active;
  struct linux_weak_watch *next;
  struct linux_weak_watch **pprev;
} linux_weak_watch_t;

typedef struct linux_cb_full {
  linux_cb base; /* MUST stay first: ABI-compatible with `linux_cb` */
  void *sig_source;
  _Atomic unsigned long sig_id;
  _Atomic int32_t refs;
  _Atomic int32_t destroyed;
  int32_t holds_source; /* 0 for MainOnly callbacks (linux_cb_new_main_only) */
} linux_cb_full;

#define LINUX_WEAK_WATCH_BUCKETS 256u
static pthread_mutex_t linux_weak_watch_mu = PTHREAD_MUTEX_INITIALIZER;
static linux_weak_watch_t *linux_weak_watch_buckets[LINUX_WEAK_WATCH_BUCKETS];
static _Atomic int64_t linux_live_weak_watches_n = 0;

MOONBIT_FFI_EXPORT int32_t linux_live_weak_watches(void) {
  linux_drain_deferred_releases();
  return (int32_t)atomic_load_explicit(&linux_live_weak_watches_n,
                                       memory_order_acquire);
}

static inline size_t linux_weak_watch_bucket(void *source, unsigned long hid) {
  uint64_t h =
      (uint64_t)(uintptr_t)source ^ ((uint64_t)hid * 0x9E3779B97F4A7C15ULL);
  h ^= h >> 33;
  h *= 0xFF51AFD7ED558CCDULL;
  h ^= h >> 33;
  return (size_t)(h & (LINUX_WEAK_WATCH_BUCKETS - 1u));
}

static void linux_weak_watch_unlink_locked(linux_weak_watch_t *w) {
  if (w->pprev != NULL) {
    *w->pprev = w->next;
    if (w->next != NULL) {
      w->next->pprev = w->pprev;
    }
    w->next = NULL;
    w->pprev = NULL;
  }
}

static void linux_weak_watch_detach_signal(void *source, unsigned long hid);

void *linux_cb_closure(void *data) { return ((linux_cb *)data)->closure; }
void *linux_cb_invoke(void *data) { return ((linux_cb *)data)->invoke; }

static void linux_cb_unref_mem(linux_cb_full *cb) {
  if (cb == NULL) {
    return;
  }
  if (atomic_fetch_sub_explicit(&cb->refs, 1, memory_order_acq_rel) == 1) {
    free(cb);
  }
}

static void linux_cb_destroy(void *data, void *gclosure) {
  (void)gclosure;
  linux_cb_full *cb = (linux_cb_full *)data;
  if (cb == NULL) {
    return;
  }
  if (atomic_exchange_explicit(&cb->destroyed, 1, memory_order_acq_rel) == 0) {
    void *sig_source = cb->sig_source;
    unsigned long sig_id =
        atomic_load_explicit(&cb->sig_id, memory_order_acquire);
    void *closure = cb->base.closure;
    cb->base.closure = NULL;
    if (sig_source != NULL && sig_id != 0 &&
        atomic_load_explicit(&linux_live_weak_watches_n, memory_order_acquire) >
            0) {
      linux_weak_watch_detach_signal(sig_source, sig_id);
    }
    atomic_fetch_sub(&linux_live_closures_n, 1);
    linux_release_mbt_ptr(closure);
    if (cb->holds_source) {
      linux_gil_source_release();
    }
  }
  linux_cb_unref_mem(cb);
}

void linux_cb_destroy_notify(void *data) { linux_cb_destroy(data, NULL); }

static linux_cb *linux_cb_new_impl(void *invoke, void *closure,
                                   int32_t holds_source) {
  linux_cb_full *cb = (linux_cb_full *)malloc(sizeof(linux_cb_full));
  cb->base.invoke = invoke;
  moonbit_incref(closure);
  cb->base.closure = closure;
  cb->sig_source = NULL;
  atomic_init(&cb->sig_id, 0);
  atomic_init(&cb->refs, 1);
  atomic_init(&cb->destroyed, 0);
  cb->holds_source = holds_source;
  atomic_fetch_add(&linux_live_closures_n, 1);
  if (holds_source) {
    linux_gil_source_acquire();
  }
  return &cb->base;
}

/* AnyThread callback: a GIL source until destroyed. Used for GObject signals,
 * GClosures, weak notifies, subclass vfuncs and generated GIO/GStreamer
 * callbacks, any of which may be invoked on a worker/streaming thread. */
linux_cb *linux_cb_new(void *invoke, void *closure) {
  return linux_cb_new_impl(invoke, closure, 1);
}

/* MainOnly callback: no GIL source. Only for callbacks that always fire on
 * the default GMainContext (home thread); the trampoline must call
 * linux_main_only_check(). The closure is still released safely from any
 * thread (linux_release_mbt_ptr defers off-home decrefs). */
linux_cb *linux_cb_new_main_only(void *invoke, void *closure) {
  return linux_cb_new_impl(invoke, closure, 0);
}

/* `tramp` is the C handler (generated per signal shape); it receives
 * (instance, args..., data) and calls linux_cb_invoke(data)(closure, ...). */
MOONBIT_FFI_EXPORT uint64_t linux_signal_connect(void *wrapped,
                                                 moonbit_string_t detailed,
                                                 void *tramp, void *invoke,
                                                 void *closure, int32_t after) {
  void *inst = linux_unwrap_gobject(wrapped);
  LINUX_STR_TMP(name, detailed);
  if (inst == NULL || name == NULL) {
    return 0;
  }
  linux_cb_full *cb = (linux_cb_full *)linux_cb_new(invoke, closure);
  cb->sig_source = inst;
  /* Retain a local ref across g_signal_connect_data so concurrent disconnect
   * cannot free `cb` before we store `cb->sig_id`. */
  atomic_fetch_add_explicit(&cb->refs, 1, memory_order_relaxed);
  unsigned long id;
  {
    LINUX_GIL_RELEASE_SCOPE;
    id = g_signal_connect_data(inst, name, tramp, cb, linux_cb_destroy,
                               after ? 1u : 0u);
  }
  if (id == 0) {
    /* g_signal_connect_data did not take the data (unknown signal). */
    linux_cb_destroy(cb, NULL);
    linux_cb_unref_mem(cb);
  } else {
    atomic_store_explicit(&cb->sig_id, id, memory_order_release);
    linux_cb_unref_mem(cb);
  }
  return (uint64_t)id;
}

MOONBIT_FFI_EXPORT void linux_signal_disconnect(void *wrapped, uint64_t id) {
  void *inst = linux_unwrap_gobject(wrapped);
  if (inst == NULL || id == 0) {
    return;
  }
  LINUX_GIL_RELEASE_SCOPE;
  g_signal_handler_disconnect(inst, (unsigned long)id);
}

MOONBIT_FFI_EXPORT void linux_signal_block(void *wrapped, uint64_t id) {
  void *inst = linux_unwrap_gobject(wrapped);
  if (inst != NULL && id != 0) {
    g_signal_handler_block(inst, (unsigned long)id);
  }
}

MOONBIT_FFI_EXPORT void linux_signal_unblock(void *wrapped, uint64_t id) {
  void *inst = linux_unwrap_gobject(wrapped);
  if (inst != NULL && id != 0) {
    g_signal_handler_unblock(inst, (unsigned long)id);
  }
}

MOONBIT_FFI_EXPORT int32_t linux_signal_is_connected(void *wrapped, uint64_t id) {
  linux_drain_deferred_releases();
  void *inst = linux_unwrap_gobject(wrapped);
  if (inst == NULL || id == 0) {
    return 0;
  }
  return g_signal_handler_is_connected(inst, (unsigned long)id) ? 1 : 0;
}

/* --- Lifecycle-bound signal disconnect ---------------------------------
 * Assumes GObject UI finalization follows GLib single-owner / main-thread
 * rules; a global mutex still serializes teardown so on_target_gone,
 * on_source_gone, and manual disconnect (linux_cb_destroy) cannot
 * double-disconnect or double-free `w`. */
static void linux_weak_watch_unref(linux_weak_watch_t *w) {
  if (w == NULL) {
    return;
  }
  if (atomic_fetch_sub_explicit(&w->refs, 1, memory_order_acq_rel) == 1) {
    g_weak_ref_clear(&w->source_weak);
    g_weak_ref_clear(&w->target_weak);
    free(w);
    atomic_fetch_sub_explicit(&linux_live_weak_watches_n, 1,
                              memory_order_acq_rel);
  }
}

static void linux_weak_watch_source_gone(void *data,
                                         void *where_the_object_was);

static void linux_weak_watch_target_gone(void *data,
                                         void *where_the_object_was) {
  (void)where_the_object_was;
  linux_weak_watch_t *w = (linux_weak_watch_t *)data;
  int claimed = 0;
  unsigned long hid = 0;
  pthread_mutex_lock(&linux_weak_watch_mu);
  if (w->active) {
    w->active = 0;
    linux_weak_watch_unlink_locked(w);
    hid = w->handler_id;
    claimed = 1;
  }
  pthread_mutex_unlock(&linux_weak_watch_mu);
  if (claimed) {
    void *src = g_weak_ref_get(&w->source_weak);
    if (src != NULL) {
      g_object_weak_unref(src, linux_weak_watch_source_gone, w);
      linux_weak_watch_unref(w);
      if (g_signal_handler_is_connected(src, hid)) {
        g_signal_handler_disconnect(src, hid);
      }
      linux_release_gobject_gil_safe(src);
    }
  }
  linux_weak_watch_unref(w);
}

static void linux_weak_watch_source_gone(void *data,
                                         void *where_the_object_was) {
  (void)where_the_object_was;
  linux_weak_watch_t *w = (linux_weak_watch_t *)data;
  int claimed = 0;
  pthread_mutex_lock(&linux_weak_watch_mu);
  if (w->active) {
    w->active = 0;
    linux_weak_watch_unlink_locked(w);
    claimed = 1;
  }
  pthread_mutex_unlock(&linux_weak_watch_mu);
  if (claimed) {
    void *tgt = g_weak_ref_get(&w->target_weak);
    if (tgt != NULL) {
      g_object_weak_unref(tgt, linux_weak_watch_target_gone, w);
      linux_weak_watch_unref(w);
      linux_release_gobject_gil_safe(tgt);
    }
  }
  linux_weak_watch_unref(w);
}

static void linux_weak_watch_detach_signal(void *source, unsigned long hid) {
  size_t b = linux_weak_watch_bucket(source, hid);
  linux_weak_watch_t *claimed = NULL;
  pthread_mutex_lock(&linux_weak_watch_mu);
  linux_weak_watch_t *cur = linux_weak_watch_buckets[b];
  while (cur != NULL) {
    linux_weak_watch_t *next = cur->next;
    if (cur->source_key == source && cur->handler_id == hid) {
      linux_weak_watch_unlink_locked(cur);
      if (cur->active) {
        cur->active = 0;
        atomic_fetch_add_explicit(&cur->refs, 1, memory_order_relaxed);
        cur->next = claimed;
        claimed = cur;
      }
    }
    cur = next;
  }
  pthread_mutex_unlock(&linux_weak_watch_mu);
  while (claimed != NULL) {
    linux_weak_watch_t *w = claimed;
    claimed = w->next;
    w->next = NULL;
    void *src = g_weak_ref_get(&w->source_weak);
    if (src != NULL) {
      g_object_weak_unref(src, linux_weak_watch_source_gone, w);
      linux_weak_watch_unref(w);
      linux_release_gobject_gil_safe(src);
    }
    void *tgt = g_weak_ref_get(&w->target_weak);
    if (tgt != NULL) {
      g_object_weak_unref(tgt, linux_weak_watch_target_gone, w);
      linux_weak_watch_unref(w);
      linux_release_gobject_gil_safe(tgt);
    }
    linux_weak_watch_unref(w);
  }
}

MOONBIT_FFI_EXPORT void linux_signal_bind_lifetime(void *source_wrapped,
                                                   uint64_t handler_id,
                                                   void *target_wrapped) {
  void *source = linux_unwrap_gobject(source_wrapped);
  void *target = linux_unwrap_gobject(target_wrapped);
  if (source == NULL || target == NULL || handler_id == 0 ||
      source == target) {
    return;
  }
  unsigned long hid = (unsigned long)handler_id;
  if (!g_signal_handler_is_connected(source, hid)) {
    return;
  }
  linux_weak_watch_t *w =
      (linux_weak_watch_t *)calloc(1, sizeof(linux_weak_watch_t));
  if (w == NULL) {
    return;
  }
  w->source_key = source;
  g_weak_ref_init(&w->source_weak, source);
  g_weak_ref_init(&w->target_weak, target);
  w->handler_id = hid;
  atomic_init(&w->refs, 2); /* 1 for target_gone, 1 for source_gone */
  w->active = 1;
  size_t b = linux_weak_watch_bucket(source, hid);
  pthread_mutex_lock(&linux_weak_watch_mu);
  w->next = linux_weak_watch_buckets[b];
  w->pprev = &linux_weak_watch_buckets[b];
  if (w->next != NULL) {
    w->next->pprev = &w->next;
  }
  linux_weak_watch_buckets[b] = w;
  atomic_fetch_add_explicit(&linux_live_weak_watches_n, 1,
                            memory_order_acq_rel);
  pthread_mutex_unlock(&linux_weak_watch_mu);
  g_object_weak_ref(target, linux_weak_watch_target_gone, w);
  g_object_weak_ref(source, linux_weak_watch_source_gone, w);
}

static void linux_weak_notify_cb(void *data, void *where_obj_was) {
  (void)where_obj_was;
  linux_cb *cb = (linux_cb *)data;
  if (cb == NULL) {
    return;
  }
  {
    LINUX_GIL_HOLD_SCOPE;
    void *closure = cb->closure;
    if (closure != NULL) {
      moonbit_incref(closure);
      ((void (*)(void *))cb->invoke)(closure);
      moonbit_decref(closure);
    }
  }
  linux_cb_destroy_notify(cb);
}

MOONBIT_FFI_EXPORT void linux_object_weak_notify(void *wrapped, void *invoke,
                                                 void *closure) {
  void *obj = linux_unwrap_gobject(wrapped);
  if (obj == NULL || invoke == NULL || closure == NULL) {
    return;
  }
  linux_cb *cb = linux_cb_new(invoke, closure);
  g_object_weak_ref(obj, linux_weak_notify_cb, cb);
}

/* Emit a signal that has no arguments and no return value. */
MOONBIT_FFI_EXPORT void linux_signal_emit_void(void *wrapped,
                                               moonbit_string_t detailed) {
  void *inst = linux_unwrap_gobject(wrapped);
  LINUX_STR_TMP(name, detailed);
  if (inst != NULL && name != NULL) {
    LINUX_GIL_RELEASE_SCOPE;
    g_signal_emit_by_name(inst, name);
  }
}

/* MoonBit passes a closure to a FuncRef callee *borrowed*: the callee neither
 * keeps nor releases it. Each trampoline therefore brackets the call with an
 * incref / decref pair, which also keeps the closure alive if the handler
 * disconnects itself while it runs (verified by the 100k-emit leak test).
 *
 * Built-in handler shapes for hand-written callers (LinuxRuntime tests and the
 * generated `GObject` helpers). Generated packages emit their own for the
 * shapes their signals need. */
static void linux_tramp_void(void *inst, void *data) {
  (void)inst;
  LINUX_GIL_HOLD_SCOPE;
  void *closure = linux_cb_closure(data);
  if (closure == NULL) {
    return;
  }
  moonbit_incref(closure);
  ((void (*)(void *))linux_cb_invoke(data))(closure);
  moonbit_decref(closure);
}

static void linux_tramp_void_obj(void *inst, void *arg, void *data) {
  (void)inst;
  LINUX_GIL_HOLD_SCOPE;
  void *closure = linux_cb_closure(data);
  if (closure == NULL) {
    return;
  }
  void *wrapped = linux_wrap_gobject_none(arg);
  moonbit_incref(closure);
  ((void (*)(void *, void *))linux_cb_invoke(data))(closure, wrapped);
  moonbit_decref(closure);
}

static void linux_tramp_void_ptr(void *inst, void *arg, void *data) {
  (void)inst;
  LINUX_GIL_HOLD_SCOPE;
  void *closure = linux_cb_closure(data);
  if (closure == NULL) {
    return;
  }
  moonbit_incref(closure);
  ((void (*)(void *, uint64_t))linux_cb_invoke(data))(closure,
                                                      (uint64_t)(uintptr_t)arg);
  moonbit_decref(closure);
}

static void linux_tramp_void_u32_u32_u32(void *inst, unsigned a, unsigned b,
                                         unsigned c, void *data) {
  (void)inst;
  LINUX_GIL_HOLD_SCOPE;
  void *closure = linux_cb_closure(data);
  if (closure == NULL) {
    return;
  }
  moonbit_incref(closure);
  ((void (*)(void *, uint32_t, uint32_t, uint32_t))linux_cb_invoke(data))(
      closure, a, b, c);
  moonbit_decref(closure);
}

static int linux_tramp_bool(void *inst, void *data) {
  (void)inst;
  LINUX_GIL_HOLD_SCOPE;
  void *closure = linux_cb_closure(data);
  if (closure == NULL) {
    return 0;
  }
  moonbit_incref(closure);
  int r = ((int32_t (*)(void *))linux_cb_invoke(data))(closure);
  moonbit_decref(closure);
  return r;
}

MOONBIT_FFI_EXPORT uint64_t linux_connect_void(void *wrapped,
                                               moonbit_string_t name,
                                               void *invoke, void *closure,
                                               int32_t after) {
  return linux_signal_connect(wrapped, name, (void *)linux_tramp_void, invoke,
                              closure, after);
}
MOONBIT_FFI_EXPORT uint64_t linux_connect_void_obj(void *wrapped,
                                                   moonbit_string_t name,
                                                   void *invoke, void *closure,
                                                   int32_t after) {
  return linux_signal_connect(wrapped, name, (void *)linux_tramp_void_obj,
                              invoke, closure, after);
}
MOONBIT_FFI_EXPORT uint64_t linux_connect_void_ptr(void *wrapped,
                                                   moonbit_string_t name,
                                                   void *invoke, void *closure,
                                                   int32_t after) {
  return linux_signal_connect(wrapped, name, (void *)linux_tramp_void_ptr,
                              invoke, closure, after);
}
MOONBIT_FFI_EXPORT uint64_t linux_connect_void_u32_u32_u32(
    void *wrapped, moonbit_string_t name, void *invoke, void *closure,
    int32_t after) {
  return linux_signal_connect(wrapped, name, (void *)linux_tramp_void_u32_u32_u32,
                              invoke, closure, after);
}
MOONBIT_FFI_EXPORT uint64_t linux_connect_bool(void *wrapped,
                                               moonbit_string_t name,
                                               void *invoke, void *closure,
                                               int32_t after) {
  return linux_signal_connect(wrapped, name, (void *)linux_tramp_bool, invoke,
                              closure, after);
}

/* --- Shared signal trampolines for LinuxTools (pass wrapped `a_self`) ----- */
#define LINUX_SIG_CONNECT_FN(shape, tramp)                                     \
  MOONBIT_FFI_EXPORT uint64_t linux_sig_connect_##shape(                       \
      void *wrapped, moonbit_string_t name, void *invoke, void *closure,       \
      int32_t after) {                                                         \
    return linux_signal_connect(wrapped, name, (void *)(tramp), invoke,        \
                                closure, after);                               \
  }

static void linux_sig_tramp_void(void *inst, void *data) {
  LINUX_GIL_HOLD_SCOPE;
  void *closure = linux_cb_closure(data);
  if (closure == NULL) {
    return;
  }
  void *a_self = linux_wrap_gobject_none(inst);
  moonbit_incref(closure);
  ((void (*)(void *, void *))linux_cb_invoke(data))(closure, a_self);
  moonbit_decref(closure);
}
LINUX_SIG_CONNECT_FN(void, linux_sig_tramp_void)

static int linux_sig_tramp_bool(void *inst, void *data) {
  LINUX_GIL_HOLD_SCOPE;
  void *closure = linux_cb_closure(data);
  if (closure == NULL) {
    return 0;
  }
  void *a_self = linux_wrap_gobject_none(inst);
  moonbit_incref(closure);
  int r = ((int32_t (*)(void *, void *))linux_cb_invoke(data))(closure, a_self);
  moonbit_decref(closure);
  return r;
}
LINUX_SIG_CONNECT_FN(bool, linux_sig_tramp_bool)

static void linux_sig_tramp_void_obj(void *inst, void *p_0, void *data) {
  LINUX_GIL_HOLD_SCOPE;
  void *closure = linux_cb_closure(data);
  if (closure == NULL) {
    return;
  }
  void *a_self = linux_wrap_gobject_none(inst);
  void *a_0 = linux_wrap_gobject_none(p_0);
  moonbit_incref(closure);
  ((void (*)(void *, void *, void *))linux_cb_invoke(data))(closure, a_self,
                                                             a_0);
  moonbit_decref(closure);
}
LINUX_SIG_CONNECT_FN(void_obj, linux_sig_tramp_void_obj)

static int linux_sig_tramp_bool_obj(void *inst, void *p_0, void *data) {
  LINUX_GIL_HOLD_SCOPE;
  void *closure = linux_cb_closure(data);
  if (closure == NULL) {
    return 0;
  }
  void *a_self = linux_wrap_gobject_none(inst);
  void *a_0 = linux_wrap_gobject_none(p_0);
  moonbit_incref(closure);
  int r = ((int32_t (*)(void *, void *, void *))linux_cb_invoke(data))(
      closure, a_self, a_0);
  moonbit_decref(closure);
  return r;
}
LINUX_SIG_CONNECT_FN(bool_obj, linux_sig_tramp_bool_obj)

static void linux_sig_tramp_void_str(void *inst, const char *p_0, void *data) {
  LINUX_GIL_HOLD_SCOPE;
  void *closure = linux_cb_closure(data);
  if (closure == NULL) {
    return;
  }
  void *a_self = linux_wrap_gobject_none(inst);
  moonbit_string_t a_0 = linux_utf8_to_string_nonnull(p_0, 0);
  moonbit_incref(closure);
  ((void (*)(void *, void *, moonbit_string_t))linux_cb_invoke(data))(
      closure, a_self, a_0);
  moonbit_decref(closure);
}
LINUX_SIG_CONNECT_FN(void_str, linux_sig_tramp_void_str)

static void linux_sig_tramp_void_str_opt(void *inst, const char *p_0,
                                         void *data) {
  LINUX_GIL_HOLD_SCOPE;
  void *closure = linux_cb_closure(data);
  if (closure == NULL) {
    return;
  }
  void *a_self = linux_wrap_gobject_none(inst);
  moonbit_string_t a_0 = linux_utf8_to_string(p_0, 0);
  moonbit_incref(closure);
  ((void (*)(void *, void *, moonbit_string_t))linux_cb_invoke(data))(
      closure, a_self, a_0);
  moonbit_decref(closure);
}
LINUX_SIG_CONNECT_FN(void_str_opt, linux_sig_tramp_void_str_opt)

static int linux_sig_tramp_bool_str(void *inst, const char *p_0, void *data) {
  LINUX_GIL_HOLD_SCOPE;
  void *closure = linux_cb_closure(data);
  if (closure == NULL) {
    return 0;
  }
  void *a_self = linux_wrap_gobject_none(inst);
  moonbit_string_t a_0 = linux_utf8_to_string_nonnull(p_0, 0);
  moonbit_incref(closure);
  int r = ((int32_t (*)(void *, void *, moonbit_string_t))linux_cb_invoke(
      data))(closure, a_self, a_0);
  moonbit_decref(closure);
  return r;
}
LINUX_SIG_CONNECT_FN(bool_str, linux_sig_tramp_bool_str)

static void linux_sig_tramp_void_bool(void *inst, int p_0, void *data) {
  LINUX_GIL_HOLD_SCOPE;
  void *closure = linux_cb_closure(data);
  if (closure == NULL) {
    return;
  }
  void *a_self = linux_wrap_gobject_none(inst);
  int32_t a_0 = p_0 ? 1 : 0;
  moonbit_incref(closure);
  ((void (*)(void *, void *, int32_t))linux_cb_invoke(data))(closure, a_self,
                                                              a_0);
  moonbit_decref(closure);
}
LINUX_SIG_CONNECT_FN(void_bool, linux_sig_tramp_void_bool)

static void linux_sig_tramp_void_i32(void *inst, int p_0, void *data) {
  LINUX_GIL_HOLD_SCOPE;
  void *closure = linux_cb_closure(data);
  if (closure == NULL) {
    return;
  }
  void *a_self = linux_wrap_gobject_none(inst);
  moonbit_incref(closure);
  ((void (*)(void *, void *, int32_t))linux_cb_invoke(data))(closure, a_self,
                                                              (int32_t)p_0);
  moonbit_decref(closure);
}
LINUX_SIG_CONNECT_FN(void_i32, linux_sig_tramp_void_i32)

static void linux_sig_tramp_void_u32(void *inst, unsigned p_0, void *data) {
  LINUX_GIL_HOLD_SCOPE;
  void *closure = linux_cb_closure(data);
  if (closure == NULL) {
    return;
  }
  void *a_self = linux_wrap_gobject_none(inst);
  moonbit_incref(closure);
  ((void (*)(void *, void *, uint32_t))linux_cb_invoke(data))(closure, a_self,
                                                               (uint32_t)p_0);
  moonbit_decref(closure);
}
LINUX_SIG_CONNECT_FN(void_u32, linux_sig_tramp_void_u32)

static void linux_sig_tramp_void_f64(void *inst, double p_0, void *data) {
  LINUX_GIL_HOLD_SCOPE;
  void *closure = linux_cb_closure(data);
  if (closure == NULL) {
    return;
  }
  void *a_self = linux_wrap_gobject_none(inst);
  moonbit_incref(closure);
  ((void (*)(void *, void *, double))linux_cb_invoke(data))(closure, a_self,
                                                             p_0);
  moonbit_decref(closure);
}
LINUX_SIG_CONNECT_FN(void_f64, linux_sig_tramp_void_f64)

static void linux_sig_tramp_void_obj_obj(void *inst, void *p_0, void *p_1,
                                         void *data) {
  LINUX_GIL_HOLD_SCOPE;
  void *closure = linux_cb_closure(data);
  if (closure == NULL) {
    return;
  }
  void *a_self = linux_wrap_gobject_none(inst);
  void *a_0 = linux_wrap_gobject_none(p_0);
  void *a_1 = linux_wrap_gobject_none(p_1);
  moonbit_incref(closure);
  ((void (*)(void *, void *, void *, void *))linux_cb_invoke(data))(
      closure, a_self, a_0, a_1);
  moonbit_decref(closure);
}
LINUX_SIG_CONNECT_FN(void_obj_obj, linux_sig_tramp_void_obj_obj)

static int linux_sig_tramp_bool_obj_obj(void *inst, void *p_0, void *p_1,
                                        void *data) {
  LINUX_GIL_HOLD_SCOPE;
  void *closure = linux_cb_closure(data);
  if (closure == NULL) {
    return 0;
  }
  void *a_self = linux_wrap_gobject_none(inst);
  void *a_0 = linux_wrap_gobject_none(p_0);
  void *a_1 = linux_wrap_gobject_none(p_1);
  moonbit_incref(closure);
  int r = ((int32_t (*)(void *, void *, void *, void *))linux_cb_invoke(data))(
      closure, a_self, a_0, a_1);
  moonbit_decref(closure);
  return r;
}
LINUX_SIG_CONNECT_FN(bool_obj_obj, linux_sig_tramp_bool_obj_obj)

static void linux_sig_tramp_void_obj_i32(void *inst, void *p_0, int p_1,
                                         void *data) {
  LINUX_GIL_HOLD_SCOPE;
  void *closure = linux_cb_closure(data);
  if (closure == NULL) {
    return;
  }
  void *a_self = linux_wrap_gobject_none(inst);
  void *a_0 = linux_wrap_gobject_none(p_0);
  moonbit_incref(closure);
  ((void (*)(void *, void *, void *, int32_t))linux_cb_invoke(data))(
      closure, a_self, a_0, (int32_t)p_1);
  moonbit_decref(closure);
}
LINUX_SIG_CONNECT_FN(void_obj_i32, linux_sig_tramp_void_obj_i32)

static void linux_sig_tramp_void_obj_u32(void *inst, void *p_0, unsigned p_1,
                                         void *data) {
  LINUX_GIL_HOLD_SCOPE;
  void *closure = linux_cb_closure(data);
  if (closure == NULL) {
    return;
  }
  void *a_self = linux_wrap_gobject_none(inst);
  void *a_0 = linux_wrap_gobject_none(p_0);
  moonbit_incref(closure);
  ((void (*)(void *, void *, void *, uint32_t))linux_cb_invoke(data))(
      closure, a_self, a_0, (uint32_t)p_1);
  moonbit_decref(closure);
}
LINUX_SIG_CONNECT_FN(void_obj_u32, linux_sig_tramp_void_obj_u32)

static int linux_sig_tramp_bool_obj_i32(void *inst, void *p_0, int p_1,
                                        void *data) {
  LINUX_GIL_HOLD_SCOPE;
  void *closure = linux_cb_closure(data);
  if (closure == NULL) {
    return 0;
  }
  void *a_self = linux_wrap_gobject_none(inst);
  void *a_0 = linux_wrap_gobject_none(p_0);
  moonbit_incref(closure);
  int r =
      ((int32_t (*)(void *, void *, void *, int32_t))linux_cb_invoke(data))(
          closure, a_self, a_0, (int32_t)p_1);
  moonbit_decref(closure);
  return r;
}
LINUX_SIG_CONNECT_FN(bool_obj_i32, linux_sig_tramp_bool_obj_i32)

static int linux_sig_tramp_bool_obj_u32(void *inst, void *p_0, unsigned p_1,
                                        void *data) {
  LINUX_GIL_HOLD_SCOPE;
  void *closure = linux_cb_closure(data);
  if (closure == NULL) {
    return 0;
  }
  void *a_self = linux_wrap_gobject_none(inst);
  void *a_0 = linux_wrap_gobject_none(p_0);
  moonbit_incref(closure);
  int r =
      ((int32_t (*)(void *, void *, void *, uint32_t))linux_cb_invoke(data))(
          closure, a_self, a_0, (uint32_t)p_1);
  moonbit_decref(closure);
  return r;
}
LINUX_SIG_CONNECT_FN(bool_obj_u32, linux_sig_tramp_bool_obj_u32)

static void linux_sig_tramp_void_i32_i32(void *inst, int p_0, int p_1,
                                         void *data) {
  LINUX_GIL_HOLD_SCOPE;
  void *closure = linux_cb_closure(data);
  if (closure == NULL) {
    return;
  }
  void *a_self = linux_wrap_gobject_none(inst);
  moonbit_incref(closure);
  ((void (*)(void *, void *, int32_t, int32_t))linux_cb_invoke(data))(
      closure, a_self, (int32_t)p_0, (int32_t)p_1);
  moonbit_decref(closure);
}
LINUX_SIG_CONNECT_FN(void_i32_i32, linux_sig_tramp_void_i32_i32)

static void linux_sig_tramp_void_f64_f64(void *inst, double p_0, double p_1,
                                         void *data) {
  LINUX_GIL_HOLD_SCOPE;
  void *closure = linux_cb_closure(data);
  if (closure == NULL) {
    return;
  }
  void *a_self = linux_wrap_gobject_none(inst);
  moonbit_incref(closure);
  ((void (*)(void *, void *, double, double))linux_cb_invoke(data))(
      closure, a_self, p_0, p_1);
  moonbit_decref(closure);
}
LINUX_SIG_CONNECT_FN(void_f64_f64, linux_sig_tramp_void_f64_f64)

static void linux_sig_tramp_void_i32_obj(void *inst, int p_0, void *p_1,
                                         void *data) {
  LINUX_GIL_HOLD_SCOPE;
  void *closure = linux_cb_closure(data);
  if (closure == NULL) {
    return;
  }
  void *a_self = linux_wrap_gobject_none(inst);
  void *a_1 = linux_wrap_gobject_none(p_1);
  moonbit_incref(closure);
  ((void (*)(void *, void *, int32_t, void *))linux_cb_invoke(data))(
      closure, a_self, (int32_t)p_0, a_1);
  moonbit_decref(closure);
}
LINUX_SIG_CONNECT_FN(void_i32_obj, linux_sig_tramp_void_i32_obj)

static void linux_sig_tramp_void_u32_u32_u32(void *inst, unsigned p_0,
                                             unsigned p_1, unsigned p_2,
                                             void *data) {
  LINUX_GIL_HOLD_SCOPE;
  void *closure = linux_cb_closure(data);
  if (closure == NULL) {
    return;
  }
  void *a_self = linux_wrap_gobject_none(inst);
  moonbit_incref(closure);
  ((void (*)(void *, void *, uint32_t, uint32_t, uint32_t))linux_cb_invoke(
      data))(closure, a_self, (uint32_t)p_0, (uint32_t)p_1, (uint32_t)p_2);
  moonbit_decref(closure);
}
LINUX_SIG_CONNECT_FN(void_u32_u32_u32, linux_sig_tramp_void_u32_u32_u32)

/* Main-loop sources. The callback returns true to keep the source. */
static int linux_source_tramp(void *data) {
  linux_main_only_check("idle/timeout");
  LINUX_GIL_HOLD_SCOPE;
  void *closure = linux_cb_closure(data);
  if (closure == NULL) {
    return 0;
  }
  moonbit_incref(closure);
  int r = ((int32_t (*)(void *))linux_cb_invoke(data))(closure) ? 1 : 0;
  moonbit_decref(closure);
  return r;
}

MOONBIT_FFI_EXPORT uint32_t linux_idle_add(void *invoke, void *closure,
                                           int32_t high_priority) {
  /* MainOnly: g_idle_add_full attaches to the default GMainContext. */
  linux_cb *cb = linux_cb_new_main_only(invoke, closure);
  LINUX_GIL_RELEASE_SCOPE;
  return g_idle_add_full(high_priority ? LINUX_G_PRIORITY_HIGH
                                       : LINUX_G_PRIORITY_DEFAULT,
                         linux_source_tramp, cb, linux_cb_destroy_notify);
}

MOONBIT_FFI_EXPORT uint32_t linux_timeout_add(uint32_t interval_ms, void *invoke,
                                              void *closure) {
  /* MainOnly: g_timeout_add_full attaches to the default GMainContext. */
  linux_cb *cb = linux_cb_new_main_only(invoke, closure);
  LINUX_GIL_RELEASE_SCOPE;
  return g_timeout_add_full(LINUX_G_PRIORITY_DEFAULT, interval_ms,
                            linux_source_tramp, cb, linux_cb_destroy_notify);
}

MOONBIT_FFI_EXPORT int32_t linux_source_remove(uint32_t id) {
  LINUX_GIL_RELEASE_SCOPE;
  return g_source_remove(id) ? 1 : 0;
}

static int linux_invoke_once_tramp(void *data) {
  LINUX_GIL_HOLD_SCOPE;
  void *closure = linux_cb_closure(data);
  if (closure == NULL) {
    return 0;
  }
  moonbit_incref(closure);
  ((void (*)(void *))linux_cb_invoke(data))(closure);
  moonbit_decref(closure);
  return 0; /* G_SOURCE_REMOVE */
}

MOONBIT_FFI_EXPORT void linux_dispatch_main_once(void *invoke, void *closure) {
  linux_cb *cb = linux_cb_new(invoke, closure);
  LINUX_GIL_RELEASE_SCOPE;
  g_main_context_invoke_full(g_main_context_default(), LINUX_G_PRIORITY_DEFAULT,
                             linux_invoke_once_tramp, cb,
                             linux_cb_destroy_notify);
}

/* --- Main loop helpers -------------------------------------------------- */
typedef struct {
  void *loop;
  int fired;
} linux_quit_loop_ctx_t;

static int linux_quit_loop(void *data) {
  linux_quit_loop_ctx_t *ctx = (linux_quit_loop_ctx_t *)data;
  ctx->fired = 1;
  g_main_loop_quit(ctx->loop);
  return 0;
}

/* Run the default main context for `ms` milliseconds, then return. */
MOONBIT_FFI_EXPORT void linux_main_run_for(uint32_t ms) {
  linux_drain_deferred_releases();
  void *loop = g_main_loop_new(NULL, 0);
  linux_quit_loop_ctx_t ctx = {loop, 0};
  unsigned tid = g_timeout_add(ms, linux_quit_loop, &ctx);
  {
    LINUX_GIL_RELEASE_SCOPE;
    g_main_loop_run(loop);
  }
  if (tid != 0 && !ctx.fired) {
    g_source_remove(tid);
  }
  g_main_loop_unref(loop);
  linux_drain_deferred_releases();
}

/* Dispatch whatever is pending without blocking. Returns the count handled. */
MOONBIT_FFI_EXPORT int32_t linux_main_iterate_pending(void) {
  linux_drain_deferred_releases();
  int32_t n = 0;
  {
    LINUX_GIL_RELEASE_SCOPE;
    while (g_main_context_iteration(NULL, 0)) {
      n += 1;
    }
  }
  linux_drain_deferred_releases();
  return n;
}

MOONBIT_FFI_EXPORT int32_t linux_application_run(void *wrapped) {
  void *app = linux_unwrap_gobject(wrapped);
  if (app == NULL) {
    return 1;
  }
  LINUX_GIL_RELEASE_SCOPE;
  return (int32_t)g_application_run(app, 0, NULL);
}

/* --- GType / property helpers ------------------------------------------- */
MOONBIT_FFI_EXPORT uint64_t linux_type_from_name(moonbit_string_t name) {
  LINUX_STR_TMP(n, name);
  if (n == NULL) {
    return 0;
  }
  return (uint64_t)g_type_from_name(n);
}

MOONBIT_FFI_EXPORT moonbit_string_t linux_type_name(uint64_t type) {
  return linux_utf8_to_string(g_type_name((linux_gtype_t)type), 0);
}

MOONBIT_FFI_EXPORT moonbit_string_t linux_instance_type_name(void *wrapped) {
  void *o = linux_unwrap_gobject(wrapped);
  if (o == NULL) {
    return linux_null_string();
  }
  return linux_utf8_to_string(g_type_name_from_instance(o), 0);
}

MOONBIT_FFI_EXPORT int32_t linux_instance_is_a(void *wrapped, uint64_t type) {
  void *o = linux_unwrap_gobject(wrapped);
  if (o == NULL || type == 0) {
    return 0;
  }
  return g_type_check_instance_is_a(o, (linux_gtype_t)type) ? 1 : 0;
}

MOONBIT_FFI_EXPORT int32_t linux_type_is_a(uint64_t type, uint64_t parent) {
  return g_type_is_a((linux_gtype_t)type, (linux_gtype_t)parent) ? 1 : 0;
}

MOONBIT_FFI_EXPORT void *linux_object_new(uint64_t type) {
  void *o = NULL;
  {
    LINUX_GIL_RELEASE_SCOPE;
    o = g_object_new_with_properties((linux_gtype_t)type, 0, NULL, NULL);
  }
  return linux_wrap_gobject_full(o);
}

/* GValue is { GType; union { ... } data[2]; } = 24 bytes. */
typedef struct {
  uint64_t v[3];
} linux_value_t;

#define LINUX_PROP_NAME(var, str)                                              \
  LINUX_STR_TMP(var, str);                                                     \
  if (var == NULL) {                                                           \
    return;                                                                    \
  }

MOONBIT_FFI_EXPORT void linux_set_property_string(void *wrapped,
                                                  moonbit_string_t name,
                                                  moonbit_string_t v) {
  void *o = linux_unwrap_gobject(wrapped);
  LINUX_PROP_NAME(n, name)
  LINUX_STR_TMP(s, v);
  if (o != NULL) {
    LINUX_GIL_RELEASE_SCOPE;
    linux_value_t val = {{0, 0, 0}};
    g_value_init(&val, LINUX_G_TYPE_STRING);
    g_value_set_string(&val, s);
    g_object_set_property(o, n, &val);
    g_value_unset(&val);
  }
}

MOONBIT_FFI_EXPORT moonbit_string_t linux_get_property_string(
    void *wrapped, moonbit_string_t name) {
  void *o = linux_unwrap_gobject(wrapped);
  LINUX_STR_TMP(n, name);
  moonbit_string_t out = NULL;
  if (o != NULL && n != NULL) {
    char *copy = NULL;
    {
      LINUX_GIL_RELEASE_SCOPE;
      linux_value_t val = {{0, 0, 0}};
      g_value_init(&val, LINUX_G_TYPE_STRING);
      g_object_get_property(o, n, &val);
      const char *raw = g_value_get_string(&val);
      if (raw != NULL) {
        copy = strdup(raw);
      }
      g_value_unset(&val);
    }
    if (copy != NULL) {
      out = linux_utf8_to_string(copy, 0);
      free(copy);
    }
  }
  return out != NULL ? out : linux_null_string();
}

#define LINUX_PROP_SCALAR(suffix, ctype, gtype_const, set_fn, get_fn, zero)    \
  MOONBIT_FFI_EXPORT void linux_set_property_##suffix(                         \
      void *wrapped, moonbit_string_t name, ctype v) {                         \
    void *o = linux_unwrap_gobject(wrapped);                                   \
    LINUX_PROP_NAME(n, name)                                                   \
    if (o != NULL) {                                                           \
      LINUX_GIL_RELEASE_SCOPE;                                                 \
      linux_value_t val = {{0, 0, 0}};                                         \
      g_value_init(&val, gtype_const);                                         \
      set_fn(&val, v);                                                         \
      g_object_set_property(o, n, &val);                                       \
      g_value_unset(&val);                                                     \
    }                                                                          \
  }                                                                            \
  MOONBIT_FFI_EXPORT ctype linux_get_property_##suffix(void *wrapped,          \
                                                       moonbit_string_t name) {\
    void *o = linux_unwrap_gobject(wrapped);                                   \
    LINUX_STR_TMP(n, name);                                                    \
    ctype out = zero;                                                          \
    if (o != NULL && n != NULL) {                                              \
      LINUX_GIL_RELEASE_SCOPE;                                                 \
      linux_value_t val = {{0, 0, 0}};                                         \
      g_value_init(&val, gtype_const);                                         \
      g_object_get_property(o, n, &val);                                       \
      out = get_fn(&val);                                                      \
      g_value_unset(&val);                                                     \
    }                                                                          \
    return out;                                                                \
  }

LINUX_PROP_SCALAR(int, int32_t, LINUX_G_TYPE_INT, g_value_set_int,
                  g_value_get_int, 0)
LINUX_PROP_SCALAR(uint, uint32_t, LINUX_G_TYPE_UINT, g_value_set_uint,
                  g_value_get_uint, 0)
LINUX_PROP_SCALAR(int64, int64_t, LINUX_G_TYPE_INT64, g_value_set_int64,
                  g_value_get_int64, 0)
LINUX_PROP_SCALAR(bool, int32_t, LINUX_G_TYPE_BOOLEAN, g_value_set_boolean,
                  g_value_get_boolean, 0)
LINUX_PROP_SCALAR(double, double, LINUX_G_TYPE_DOUBLE, g_value_set_double,
                  g_value_get_double, 0.0)

MOONBIT_FFI_EXPORT void linux_set_property_object(void *wrapped,
                                                  moonbit_string_t name,
                                                  void *value_wrapped) {
  void *o = linux_unwrap_gobject(wrapped);
  void *v = linux_unwrap_gobject(value_wrapped);
  LINUX_PROP_NAME(n, name)
  if (o != NULL) {
    LINUX_GIL_RELEASE_SCOPE;
    linux_value_t val = {{0, 0, 0}};
    g_value_init(&val, LINUX_G_TYPE_OBJECT);
    g_value_set_object(&val, v);
    g_object_set_property(o, n, &val);
    g_value_unset(&val);
  }
}

/* New strong handle, or NULL when the property holds NULL. */
MOONBIT_FFI_EXPORT void *linux_get_property_object(void *wrapped,
                                                   moonbit_string_t name) {
  void *o = linux_unwrap_gobject(wrapped);
  LINUX_STR_TMP(n, name);
  void *raw_obj = NULL;
  if (o != NULL && n != NULL) {
    LINUX_GIL_RELEASE_SCOPE;
    linux_value_t val = {{0, 0, 0}};
    g_value_init(&val, LINUX_G_TYPE_OBJECT);
    g_object_get_property(o, n, &val);
    raw_obj = g_value_get_object(&val);
    if (raw_obj != NULL) {
      g_object_ref_sink(raw_obj);
    }
    g_value_unset(&val);
  }
  return raw_obj != NULL ? linux_make_gobject(raw_obj) : NULL;
}

static size_t linux_find_prop_value_type(void *obj, const char *name) {
  if (obj == NULL || name == NULL) return 0;
  void *g_class = *(void **)obj;
  if (g_class == NULL) return 0;
  void *pspec = g_object_class_find_property(g_class, name);
  if (pspec == NULL) return 0;
  /* GParamSpec.value_type is at offset 24 on LP64. */
  return *(const size_t *)((const char *)pspec + 24);
}

static size_t linux_class_find_prop_value_type(size_t gtype, const char *name) {
  void *klass = g_type_class_ref((linux_gtype_t)gtype);
  if (klass == NULL) return 0;
  void *pspec = g_object_class_find_property(klass, name);
  size_t vt = pspec != NULL ? *(const size_t *)((const char *)pspec + 24) : 0;
  g_type_class_unref(klass);
  return vt;
}

LINUX_PROP_SCALAR(float, float, LINUX_G_TYPE_FLOAT, g_value_set_float,
                  g_value_get_float, 0.0f)

MOONBIT_FFI_EXPORT void linux_set_property_enum(void *wrapped,
                                                moonbit_string_t name,
                                                int32_t v) {
  void *o = linux_unwrap_gobject(wrapped);
  LINUX_PROP_NAME(n, name)
  size_t vt = linux_find_prop_value_type(o, n);
  if (o != NULL && vt != 0) {
    LINUX_GIL_RELEASE_SCOPE;
    linux_value_t val = {{0, 0, 0}};
    g_value_init(&val, vt);
    g_value_set_enum(&val, v);
    g_object_set_property(o, n, &val);
    g_value_unset(&val);
  }
}

MOONBIT_FFI_EXPORT int32_t linux_get_property_enum(void *wrapped,
                                                   moonbit_string_t name) {
  void *o = linux_unwrap_gobject(wrapped);
  LINUX_STR_TMP(n, name);
  int32_t out = 0;
  size_t vt = linux_find_prop_value_type(o, n);
  if (o != NULL && n != NULL && vt != 0) {
    LINUX_GIL_RELEASE_SCOPE;
    linux_value_t val = {{0, 0, 0}};
    g_value_init(&val, vt);
    g_object_get_property(o, n, &val);
    out = g_value_get_enum(&val);
    g_value_unset(&val);
  }
  return out;
}

MOONBIT_FFI_EXPORT void linux_set_property_flags(void *wrapped,
                                                 moonbit_string_t name,
                                                 uint32_t v) {
  void *o = linux_unwrap_gobject(wrapped);
  LINUX_PROP_NAME(n, name)
  size_t vt = linux_find_prop_value_type(o, n);
  if (o != NULL && vt != 0) {
    LINUX_GIL_RELEASE_SCOPE;
    linux_value_t val = {{0, 0, 0}};
    g_value_init(&val, vt);
    g_value_set_flags(&val, v);
    g_object_set_property(o, n, &val);
    g_value_unset(&val);
  }
}

MOONBIT_FFI_EXPORT uint32_t linux_get_property_flags(void *wrapped,
                                                     moonbit_string_t name) {
  void *o = linux_unwrap_gobject(wrapped);
  LINUX_STR_TMP(n, name);
  uint32_t out = 0;
  size_t vt = linux_find_prop_value_type(o, n);
  if (o != NULL && n != NULL && vt != 0) {
    LINUX_GIL_RELEASE_SCOPE;
    linux_value_t val = {{0, 0, 0}};
    g_value_init(&val, vt);
    g_object_get_property(o, n, &val);
    out = g_value_get_flags(&val);
    g_value_unset(&val);
  }
  return out;
}

MOONBIT_FFI_EXPORT void linux_set_property_boxed(void *wrapped,
                                                 moonbit_string_t name,
                                                 void *value_wrapped) {
  void *o = linux_unwrap_gobject(wrapped);
  void *v = linux_unwrap_boxed(value_wrapped);
  LINUX_PROP_NAME(n, name)
  size_t vt = linux_find_prop_value_type(o, n);
  if (o != NULL && vt != 0) {
    LINUX_GIL_RELEASE_SCOPE;
    linux_value_t val = {{0, 0, 0}};
    g_value_init(&val, vt);
    g_value_set_boxed(&val, v);
    g_object_set_property(o, n, &val);
    g_value_unset(&val);
  }
}

MOONBIT_FFI_EXPORT void *linux_get_property_boxed(void *wrapped,
                                                  moonbit_string_t name) {
  void *o = linux_unwrap_gobject(wrapped);
  LINUX_STR_TMP(n, name);
  void *dup = NULL;
  size_t vt = linux_find_prop_value_type(o, n);
  if (o != NULL && n != NULL && vt != 0) {
    LINUX_GIL_RELEASE_SCOPE;
    linux_value_t val = {{0, 0, 0}};
    g_value_init(&val, vt);
    g_object_get_property(o, n, &val);
    dup = g_value_dup_boxed(&val);
    g_value_unset(&val);
  }
  return dup != NULL ? linux_wrap_boxed(dup, vt, NULL, NULL, 1) : NULL;
}

MOONBIT_FFI_EXPORT void linux_set_property_variant(void *wrapped,
                                                   moonbit_string_t name,
                                                   void *value_wrapped) {
  void *o = linux_unwrap_gobject(wrapped);
  void *v = linux_unwrap_boxed(value_wrapped);
  LINUX_PROP_NAME(n, name)
  if (o != NULL) {
    LINUX_GIL_RELEASE_SCOPE;
    linux_value_t val = {{0, 0, 0}};
    g_value_init(&val, LINUX_G_TYPE_VARIANT);
    g_value_set_variant(&val, v);
    g_object_set_property(o, n, &val);
    g_value_unset(&val);
  }
}

MOONBIT_FFI_EXPORT void *linux_get_property_variant(void *wrapped,
                                                    moonbit_string_t name) {
  void *o = linux_unwrap_gobject(wrapped);
  LINUX_STR_TMP(n, name);
  void *dup = NULL;
  if (o != NULL && n != NULL) {
    LINUX_GIL_RELEASE_SCOPE;
    linux_value_t val = {{0, 0, 0}};
    g_value_init(&val, LINUX_G_TYPE_VARIANT);
    g_object_get_property(o, n, &val);
    dup = g_value_dup_variant(&val);
    g_value_unset(&val);
  }
  return dup != NULL ? linux_wrap_boxed(dup, 0, (void *)g_variant_ref_sink,
                                        (void *)g_variant_unref, 1)
                     : NULL;
}

/* Construct-only / multi-property object construction (`g_object_new_with_properties`). */
MOONBIT_FFI_EXPORT void *linux_object_new_with_properties(
    uint64_t type, void *names_arr, int32_t *kinds, int64_t *ivals,
    double *dvals, void *svals, void *objs, void *boxes) {
  int32_t n = names_arr != NULL ? Moonbit_array_length(names_arr) : 0;
  if (n <= 0 || kinds == NULL) {
    return linux_object_new(type);
  }
  int32_t kinds_n = Moonbit_array_length(kinds);
  if (kinds_n < n) {
    n = kinds_n;
  }
  if (n <= 0) {
    return linux_object_new(type);
  }
  int32_t ivals_n = ivals != NULL ? Moonbit_array_length(ivals) : 0;
  int32_t dvals_n = dvals != NULL ? Moonbit_array_length(dvals) : 0;
  int32_t svals_n = svals != NULL ? Moonbit_array_length(svals) : 0;
  int32_t objs_n = objs != NULL ? Moonbit_array_length(objs) : 0;
  int32_t boxes_n = boxes != NULL ? Moonbit_array_length(boxes) : 0;
  moonbit_string_t *mnames = (moonbit_string_t *)names_arr;
  moonbit_string_t *mstrs = (moonbit_string_t *)svals;
  void **mobjs = (void **)objs;
  void **mboxes = (void **)boxes;
  const char **cnames = (const char **)calloc((size_t)n, sizeof(char *));
  linux_value_t *vals = (linux_value_t *)calloc((size_t)n, sizeof(linux_value_t));
  if (cnames == NULL || vals == NULL) {
    free(cnames);
    free(vals);
    return NULL;
  }
  int32_t actual = 0;
  for (int32_t i = 0; i < n; i++) {
    char *cn = linux_string_to_utf8(mnames[i]);
    if (cn == NULL) continue;
    int32_t k = kinds[i];
    size_t vt = 0;
    if (k == 1) vt = LINUX_G_TYPE_STRING;
    else if (k == 2) vt = LINUX_G_TYPE_INT;
    else if (k == 3) vt = LINUX_G_TYPE_BOOLEAN;
    else if (k == 4) vt = LINUX_G_TYPE_DOUBLE;
    else if (k == 5) vt = LINUX_G_TYPE_INT64;
    else if (k == 6) vt = 7 << 2; /* G_TYPE_UINT */
    else if (k == 7) vt = LINUX_G_TYPE_FLOAT;
    else if (k == 8) vt = linux_class_find_prop_value_type((size_t)type, cn);
    else if (k == 9 || k == 10 || k == 11) vt = linux_class_find_prop_value_type((size_t)type, cn);
    else if (k == 12) vt = LINUX_G_TYPE_VARIANT;
    if (k == 8 && vt == 0) vt = LINUX_G_TYPE_OBJECT;
    if (vt == 0) {
      free(cn);
      continue;
    }
    cnames[actual] = cn;
    g_value_init(&vals[actual], vt);
    if (k == 1) {
      char *sv = (mstrs != NULL && i < svals_n) ? linux_string_to_utf8(mstrs[i]) : NULL;
      g_value_set_string(&vals[actual], sv);
      free(sv);
    } else if (k == 2) {
      g_value_set_int(&vals[actual], (ivals != NULL && i < ivals_n) ? (int32_t)ivals[i] : 0);
    } else if (k == 3) {
      g_value_set_boolean(&vals[actual], (ivals != NULL && i < ivals_n && ivals[i] != 0) ? 1 : 0);
    } else if (k == 4) {
      g_value_set_double(&vals[actual], (dvals != NULL && i < dvals_n) ? dvals[i] : 0.0);
    } else if (k == 5) {
      g_value_set_int64(&vals[actual], (ivals != NULL && i < ivals_n) ? ivals[i] : 0);
    } else if (k == 6) {
      g_value_set_uint(&vals[actual], (ivals != NULL && i < ivals_n) ? (uint32_t)ivals[i] : 0u);
    } else if (k == 7) {
      g_value_set_float(&vals[actual], (dvals != NULL && i < dvals_n) ? (float)dvals[i] : 0.0f);
    } else if (k == 8) {
      g_value_set_object(&vals[actual], (mobjs != NULL && i < objs_n) ? linux_unwrap_gobject(mobjs[i]) : NULL);
    } else if (k == 9) {
      g_value_set_boxed(&vals[actual], (mboxes != NULL && i < boxes_n) ? linux_unwrap_boxed(mboxes[i]) : NULL);
    } else if (k == 10) {
      g_value_set_enum(&vals[actual], (ivals != NULL && i < ivals_n) ? (int32_t)ivals[i] : 0);
    } else if (k == 11) {
      g_value_set_flags(&vals[actual], (ivals != NULL && i < ivals_n) ? (uint32_t)ivals[i] : 0u);
    } else if (k == 12) {
      g_value_set_variant(&vals[actual], (mboxes != NULL && i < boxes_n) ? linux_unwrap_boxed(mboxes[i]) : NULL);
    }
    actual++;
  }
  void *o = NULL;
  {
    LINUX_GIL_RELEASE_SCOPE;
    o = g_object_new_with_properties((linux_gtype_t)type, (unsigned)actual,
                                     cnames, vals);
  }
  for (int32_t i = 0; i < actual; i++) {
    g_value_unset(&vals[i]);
    free((void *)cnames[i]);
  }
  free(cnames);
  free(vals);
  return linux_wrap_gobject_full(o);
}

MOONBIT_FFI_EXPORT void *linux_object_new_with_gvalues(uint64_t type,
                                                       void *names_arr,
                                                       void *gvals_arr) {
  int32_t n = names_arr != NULL ? Moonbit_array_length(names_arr) : 0;
  if (n <= 0 || gvals_arr == NULL) {
    return linux_object_new(type);
  }
  int32_t gvals_n = Moonbit_array_length(gvals_arr);
  if (gvals_n < n) {
    n = gvals_n;
  }
  if (n <= 0) {
    return linux_object_new(type);
  }
  moonbit_string_t *mnames = (moonbit_string_t *)names_arr;
  void **mgvals = (void **)gvals_arr;
  const char **cnames = (const char **)calloc((size_t)n, sizeof(char *));
  linux_value_t *vals =
      (linux_value_t *)calloc((size_t)n, sizeof(linux_value_t));
  if (cnames == NULL || vals == NULL) {
    free(cnames);
    free(vals);
    return NULL;
  }
  int32_t actual = 0;
  for (int32_t i = 0; i < n; i++) {
    char *cn = linux_string_to_utf8(mnames[i]);
    const void *src = linux_unwrap_boxed(mgvals[i]);
    if (cn == NULL || src == NULL) {
      free(cn);
      continue;
    }
    size_t vt = *(const size_t *)src;
    if (vt == 0) {
      free(cn);
      continue;
    }
    cnames[actual] = cn;
    g_value_init(&vals[actual], vt);
    g_value_copy(src, &vals[actual]);
    actual++;
  }
  void *o = NULL;
  {
    LINUX_GIL_RELEASE_SCOPE;
    o = g_object_new_with_properties((linux_gtype_t)type, (unsigned)actual,
                                     cnames, vals);
  }
  for (int32_t i = 0; i < actual; i++) {
    g_value_unset(&vals[i]);
    free((void *)cnames[i]);
  }
  free(cnames);
  free(vals);
  return linux_wrap_gobject_full(o);
}

/* GValue & GClosure helpers. */
MOONBIT_FFI_EXPORT void *linux_gvalue_new(uint64_t gtype) {
  linux_value_t *v = (linux_value_t *)g_malloc0(sizeof(linux_value_t));
  if (gtype != 0) {
    g_value_init(v, (linux_gtype_t)gtype);
  }
  return linux_wrap_boxed(v, g_value_get_type(), NULL, NULL, 1);
}

MOONBIT_FFI_EXPORT void *linux_gvalue_get_boxed(void *wrapped) {
  void *v = linux_unwrap_boxed(wrapped);
  if (v == NULL) return NULL;
  size_t vt = *(const size_t *)v;
  void *ptr = g_value_get_boxed(v);
  return linux_wrap_boxed(ptr, vt, NULL, NULL, 0);
}

MOONBIT_FFI_EXPORT void *linux_gvalue_dup_boxed(void *wrapped) {
  void *v = linux_unwrap_boxed(wrapped);
  if (v == NULL) return NULL;
  size_t vt = *(const size_t *)v;
  void *ptr = g_value_dup_boxed(v);
  return linux_wrap_boxed(ptr, vt, NULL, NULL, 1);
}

MOONBIT_FFI_EXPORT void linux_gvalue_set_boxed(void *wrapped, void *box_wrapped) {
  void *v = linux_unwrap_boxed(wrapped);
  if (v != NULL) {
    g_value_set_boxed(v, linux_unwrap_boxed(box_wrapped));
  }
}

MOONBIT_FFI_EXPORT uint64_t linux_gvalue_type(void *wrapped) {
  void *v = linux_unwrap_boxed(wrapped);
  if (v == NULL) return 0;
  return (uint64_t)(*(const size_t *)v);
}

static void linux_gclosure_marshal(void *closure, void *return_value,
                                   unsigned n_param_values,
                                   const void *param_values,
                                   void *invocation_hint, void *marshal_data) {
  (void)closure;
  (void)invocation_hint;
  (void)marshal_data;
  /* GClosure.data is at offset 16 (after ref/flags/marshal) — wait: pass cb as marshal_data or read GClosure.data */
  void *cb_ptr = *(void **)((char *)closure + 16);
  linux_cb *cb = (linux_cb *)cb_ptr;
  if (cb == NULL || cb->closure == NULL) return;
  LINUX_GIL_HOLD_SCOPE;
  size_t gv_gt = g_value_get_type();
  void **arr = moonbit_make_ref_array_raw((int32_t)n_param_values);
  const char *pv = (const char *)param_values;
  for (unsigned i = 0; i < n_param_values; i++) {
    void *copy = g_malloc0(sizeof(linux_value_t));
    const void *src = (const void *)(pv + (size_t)i * sizeof(linux_value_t));
    size_t vt = *(const size_t *)src;
    if (vt != 0) {
      g_value_init(copy, vt);
      g_value_copy(src, copy);
    }
    arr[i] = linux_wrap_boxed(copy, gv_gt, NULL, NULL, 1);
  }
  void *mbt_closure = cb->closure;
  void *mbt_invoke = cb->invoke;
  if (mbt_closure == NULL || mbt_invoke == NULL) {
    moonbit_decref(arr);
    return;
  }
  moonbit_incref(mbt_closure);
  void *ret_wrapped = ((void *(*)(void *, void *))mbt_invoke)(mbt_closure, arr);
  moonbit_decref(mbt_closure);
  if (return_value != NULL && ret_wrapped != NULL) {
    void *rv = linux_unwrap_boxed(ret_wrapped);
    if (rv != NULL) {
      g_value_copy(rv, return_value);
    }
  }
  if (ret_wrapped != NULL) {
    moonbit_decref(ret_wrapped);
  }
}

static void linux_gclosure_finalize(void *notify_data, void *closure) {
  (void)closure;
  linux_cb_destroy_notify(notify_data);
}

MOONBIT_FFI_EXPORT void *linux_closure_new(void *invoke, void *closure,
                                           size_t closure_gtype) {
  linux_cb *cb = linux_cb_new(invoke, closure);
  void *gc = g_closure_new_simple(32, cb);
  g_closure_ref(gc);
  g_closure_sink(gc);
  g_closure_set_marshal(gc, (void *)linux_gclosure_marshal);
  g_closure_add_finalize_notifier(gc, cb, linux_gclosure_finalize);
  return linux_wrap_boxed(gc, closure_gtype, NULL, NULL, 1);
}

/* --- String helpers exposed to MoonBit ---------------------------------- */

/* UTF-8 bytes of `s` (no trailing NUL). Empty Bytes for the `None` sentinel. */
MOONBIT_FFI_EXPORT moonbit_bytes_t linux_string_to_utf8_bytes(moonbit_string_t s) {
  char stack_buf[256];
  size_t n = 0;
  char *u = linux_string_to_utf8_impl(s, stack_buf, sizeof(stack_buf), &n);
  moonbit_bytes_t out = moonbit_make_bytes_raw((int32_t)n);
  if (n > 0 && u != NULL) {
    memcpy(out, u, n);
  }
  if (u != stack_buf) {
    free(u);
  }
  return out;
}

/* Like linux_string_to_utf8_bytes, plus a trailing NUL: a C string. */
MOONBIT_FFI_EXPORT moonbit_bytes_t linux_string_to_utf8_cstr(moonbit_string_t s) {
  char stack_buf[256];
  size_t n = 0;
  char *u = linux_string_to_utf8_impl(s, stack_buf, sizeof(stack_buf), &n);
  moonbit_bytes_t out = moonbit_make_bytes_raw((int32_t)n + 1);
  if (n > 0 && u != NULL) {
    memcpy(out, u, n);
  }
  out[n] = 0;
  if (u != stack_buf) {
    free(u);
  }
  return out;
}

/* UTF-8 bytes (not necessarily NUL-terminated; embedded NULs preserved) -> String. */
MOONBIT_FFI_EXPORT moonbit_string_t linux_utf8_bytes_to_string(moonbit_bytes_t b) {
  if (b == NULL) {
    return moonbit_make_string_raw(0);
  }
  size_t n = (size_t)Moonbit_array_length(b);
  return linux_utf8_to_string_n((const char *)b, n, 0);
}

/* Take ownership of a raw `GError *` (for hand-written bindings). */
MOONBIT_FFI_EXPORT void linux_stash_gerror_addr(uint64_t raw) {
  linux_stash_gerror((void *)(uintptr_t)raw);
}

/* --- String arrays (GStrv / char **) ------------------------------------ */
static void **linux_null_strv_arr = NULL;

MOONBIT_FFI_EXPORT void *linux_null_strv(void) {
  if (linux_null_strv_arr == NULL) {
    void **a = moonbit_make_ref_array_raw(1);
    a[0] = linux_null_string();
    linux_null_strv_arr = a;
  }
  moonbit_incref(linux_null_strv_arr);
  return linux_null_strv_arr;
}

MOONBIT_FFI_EXPORT int32_t linux_is_null_strv(void *arr) {
  return linux_null_strv_arr != NULL && arr == linux_null_strv_arr ? 1 : 0;
}

char **linux_strv_from_mbt(void *arr) {
  if (arr == NULL || (linux_null_strv_arr != NULL && arr == (void *)linux_null_strv_arr)) {
    return NULL;
  }
  moonbit_string_t *items = (moonbit_string_t *)arr;
  int32_t n = Moonbit_array_length(items);
  char **out = (char **)calloc((size_t)(n > 0 ? n : 0) + 1, sizeof(char *));
  if (out == NULL) {
    return NULL;
  }
  for (int32_t i = 0; i < n; i++) {
    out[i] = linux_string_to_utf8(items[i]);
  }
  out[n > 0 ? n : 0] = NULL;
  return out;
}

void linux_strv_free_temp(char **strv) {
  if (strv == NULL) {
    return;
  }
  for (size_t i = 0; strv[i] != NULL; i++) {
    free(strv[i]);
  }
  free(strv);
}

void *linux_strv_to_mbt(char **strv, int32_t transfer_mode) {
  if (strv == NULL) {
    return linux_null_strv();
  }
  int32_t n = 0;
  while (strv[n] != NULL) {
    n++;
  }
  void **arr = moonbit_make_ref_array_raw(n);
  for (int32_t i = 0; i < n; i++) {
    arr[i] = linux_utf8_to_string_nonnull(strv[i], 0);
  }
  if (transfer_mode == 2) {
    g_strfreev(strv);
  } else if (transfer_mode == 1) {
    g_free(strv);
  }
  return arr;
}

void *linux_strv_to_mbt_nonnull(char **strv, int32_t transfer_mode) {
  if (strv == NULL) {
    return moonbit_make_ref_array_raw(0);
  }
  return linux_strv_to_mbt(strv, transfer_mode);
}

/* --- GLib GBytes <-> MoonBit Bytes -------------------------------------- */
MOONBIT_FFI_EXPORT void *linux_gbytes_new_from_bytes(moonbit_bytes_t b) {
  size_t n = (size_t)Moonbit_array_length(b);
  const void *src = n > 0 ? (const void *)b : (const void *)"";
  void *gb;
  {
    LINUX_GIL_LEAF_SCOPE;
    gb = g_bytes_new(src, n);
  }
  return linux_wrap_boxed(gb, g_bytes_get_type(), (void *)g_bytes_ref,
                          (void *)g_bytes_unref, 1);
}

MOONBIT_FFI_EXPORT void *linux_gbytes_new_from_bytes_slice(moonbit_bytes_t b,
                                                           int32_t off,
                                                           int32_t len) {
  int32_t total = b != NULL ? Moonbit_array_length(b) : 0;
  if (off < 0) off = 0;
  if (len < 0) len = 0;
  if (off > total) off = total;
  if (len > total - off) len = total - off;
  const void *src = (len > 0 && b != NULL)
                        ? (const void *)((const uint8_t *)b + off)
                        : (const void *)"";
  void *gb;
  {
    LINUX_GIL_LEAF_SCOPE;
    gb = g_bytes_new(src, (size_t)len);
  }
  return linux_wrap_boxed(gb, g_bytes_get_type(), (void *)g_bytes_ref,
                          (void *)g_bytes_unref, 1);
}

MOONBIT_FFI_EXPORT moonbit_bytes_t linux_gbytes_to_bytes(void *wrapped) {
  void *gb = linux_unwrap_boxed(wrapped);
  if (gb == NULL) {
    return moonbit_make_bytes_raw(0);
  }
  size_t sz = 0;
  const void *data = g_bytes_get_data(gb, &sz);
  if (sz > (size_t)INT32_MAX) {
    return moonbit_make_bytes_raw(0);
  }
  moonbit_bytes_t out = moonbit_make_bytes_raw((int32_t)sz);
  if (sz > 0 && data != NULL) {
    LINUX_GIL_LEAF_SCOPE;
    memcpy(out, data, sz);
  }
  return out;
}

MOONBIT_FFI_EXPORT moonbit_string_t linux_gvariant_get_string(void *wrapped) {
  void *gv = linux_unwrap_boxed(wrapped);
  if (gv == NULL) {
    return moonbit_make_string_raw(0);
  }
  size_t len = 0;
  const char *s = g_variant_get_string(gv, &len);
  if (s == NULL) {
    return moonbit_make_string_raw(0);
  }
  return linux_utf8_to_string_n(s, len, 0);
}

/* --- GLib MainContext external event loop driver ------------------------ */
typedef struct {
  int fd;
  unsigned short events;
  unsigned short revents;
} linux_gpollfd_t;

static _Atomic int32_t linux_glib_driver_active_flag = 0;
static _Atomic int32_t linux_async_notify_pending = 0;

MOONBIT_FFI_EXPORT void linux_async_signal_notify(void) {
  atomic_store(&linux_async_notify_pending, 1);
  g_main_context_wakeup(g_main_context_default());
}

MOONBIT_FFI_EXPORT void linux_glib_driver_set_active(int32_t active) {
  atomic_store(&linux_glib_driver_active_flag, active ? 1 : 0);
}

MOONBIT_FFI_EXPORT int32_t linux_glib_driver_is_active(void) {
  return atomic_load(&linux_glib_driver_active_flag) != 0 ? 1 : 0;
}

MOONBIT_FFI_EXPORT int32_t linux_async_consume_notify(void) {
  return atomic_exchange(&linux_async_notify_pending, 0) != 0 ? 1 : 0;
}

MOONBIT_FFI_EXPORT int32_t linux_is_main_thread(void) {
  return linux_is_home_thread() ? 1 : 0;
}

/* Safe to invoke from any foreign thread: touches zero MoonBit RC. */
MOONBIT_FFI_EXPORT void linux_glib_driver_wakeup(void) {
  g_main_context_wakeup(g_main_context_default());
}

MOONBIT_FFI_EXPORT void linux_glib_driver_poll(int32_t timeout_ms) {
  linux_drain_deferred_releases();
  void *ctx = g_main_context_default();
  {
    LINUX_GIL_RELEASE_SCOPE;
    if (timeout_ms == 0) {
      while (g_main_context_iteration(ctx, 0)) {
      }
    } else {
      if (g_main_context_acquire(ctx)) {
        int max_prio = 0;
        int ctx_timeout = -1;
        linux_gpollfd_t stack_fds[64];
        linux_gpollfd_t *fds = stack_fds;
        int alloc_fds = 64;
        (void)g_main_context_prepare(ctx, &max_prio);
        int nfds = g_main_context_query(ctx, max_prio, &ctx_timeout, fds, alloc_fds);
        while (nfds > alloc_fds) {
          if (fds != stack_fds) {
            free(fds);
          }
          alloc_fds = nfds;
          fds = (linux_gpollfd_t *)malloc((size_t)alloc_fds * sizeof(linux_gpollfd_t));
          if (fds == NULL) {
            nfds = 0;
            break;
          }
          nfds = g_main_context_query(ctx, max_prio, &ctx_timeout, fds, alloc_fds);
        }
        int eff_timeout = timeout_ms;
        if (ctx_timeout >= 0 && (eff_timeout < 0 || ctx_timeout < eff_timeout)) {
          eff_timeout = ctx_timeout;
        }
        if (atomic_load(&linux_async_notify_pending) != 0) {
          eff_timeout = 0;
        }
        if (fds != NULL) {
          g_poll(fds, (unsigned)nfds, eff_timeout);
          if (g_main_context_check(ctx, max_prio, fds, nfds)) {
            g_main_context_dispatch(ctx);
          }
        }
        if (fds != NULL && fds != stack_fds) {
          free(fds);
        }
        g_main_context_release(ctx);
      }
      while (g_main_context_iteration(ctx, 0)) {
      }
    }
  }
  linux_drain_deferred_releases();
}

/* --- GioAsyncBox (thread-safe GAsyncReadyCallback -> MoonBit async) ----- */
typedef struct {
  pthread_mutex_t mu;
  _Atomic int refs;
  int ready;
  int wake_fd;
  void *result_obj; /* +1 GAsyncResult* */
} linux_gio_async_box_t;

typedef struct {
  linux_gio_async_box_t *box;
} linux_gio_async_handle_t;

static void linux_gio_async_box_drop_internal(linux_gio_async_box_t *b,
                                              int defer_unref) {
  if (b == NULL) {
    return;
  }
  if (atomic_fetch_sub_explicit(&b->refs, 1, memory_order_acq_rel) == 1) {
    void *res = b->result_obj;
    b->result_obj = NULL;
    pthread_mutex_destroy(&b->mu);
    free(b);
    if (res != NULL) {
      if (defer_unref || LINUX_GIL_HELD()) {
        linux_defer_native_release(res, 0, NULL, LINUX_DEFER_REL_GOBJECT);
      } else {
        g_object_unref(res);
      }
    }
  }
}

static void linux_gio_async_box_drop_raw(linux_gio_async_box_t *b) {
  linux_gio_async_box_drop_internal(b, 0);
}

static void linux_gio_async_handle_finalize(void *p) {
  linux_gio_async_handle_t *h = (linux_gio_async_handle_t *)p;
  if (h->box != NULL) {
    linux_gio_async_box_t *b = h->box;
    h->box = NULL;
    linux_gio_async_box_drop_internal(b, 1);
  }
}

static void linux_write_wake_byte(int fd) {
  if (fd < 0) {
    return;
  }
  uint8_t byte = 1;
  ssize_t r;
  do {
    r = write(fd, &byte, 1);
  } while (r < 0 && errno == EINTR);
}

static void linux_gio_async_ready_cb(void *source_object, void *res,
                                     void *user_data) {
  (void)source_object;
  linux_gio_async_box_t *b = (linux_gio_async_box_t *)user_data;
  if (b == NULL) {
    return;
  }
  void *held = res != NULL ? g_object_ref(res) : NULL;
  pthread_mutex_lock(&b->mu);
  if (!b->ready) {
    b->ready = 1;
    b->result_obj = held;
    held = NULL;
  }
  int fd = b->wake_fd;
  b->wake_fd = -1;
  if (fd >= 0) {
    linux_write_wake_byte(fd);
  }
  pthread_mutex_unlock(&b->mu);
  if (held != NULL) {
    linux_release_gobject_gil_safe(held);
  }
  linux_async_signal_notify();
  linux_gio_async_box_drop_raw(b);
}

MOONBIT_FFI_EXPORT void *linux_gio_async_box_new(void) {
  LINUX_GIL_HOLD_SCOPE;
  linux_gio_async_box_t *b =
      (linux_gio_async_box_t *)calloc(1, sizeof(linux_gio_async_box_t));
  pthread_mutex_init(&b->mu, NULL);
  atomic_init(&b->refs, 1);
  b->ready = 0;
  b->wake_fd = -1;
  b->result_obj = NULL;
  linux_gio_async_handle_t *h =
      (linux_gio_async_handle_t *)moonbit_make_external_object(
          linux_gio_async_handle_finalize, sizeof(linux_gio_async_handle_t));
  h->box = b;
  return h;
}

MOONBIT_FFI_EXPORT uint64_t linux_gio_async_box_callback_addr(void) {
  return (uint64_t)(uintptr_t)&linux_gio_async_ready_cb;
}

MOONBIT_FFI_EXPORT uint64_t linux_gio_async_box_userdata_retain(void *wrapped) {
  linux_gio_async_handle_t *h = (linux_gio_async_handle_t *)wrapped;
  if (h == NULL || h->box == NULL) {
    return 0;
  }
  atomic_fetch_add(&h->box->refs, 1);
  return (uint64_t)(uintptr_t)h->box;
}

MOONBIT_FFI_EXPORT int32_t linux_gio_async_box_is_ready(void *wrapped) {
  linux_gio_async_handle_t *h = (linux_gio_async_handle_t *)wrapped;
  if (h == NULL || h->box == NULL) {
    return 1;
  }
  pthread_mutex_lock(&h->box->mu);
  int ready = h->box->ready;
  pthread_mutex_unlock(&h->box->mu);
  return ready ? 1 : 0;
}

MOONBIT_FFI_EXPORT int32_t linux_gio_async_box_arm_fd(void *wrapped, int32_t fd) {
  linux_gio_async_handle_t *h = (linux_gio_async_handle_t *)wrapped;
  if (h == NULL || h->box == NULL) {
    return 1;
  }
  pthread_mutex_lock(&h->box->mu);
  int ready = h->box->ready;
  if (!ready) {
    h->box->wake_fd = fd;
  }
  pthread_mutex_unlock(&h->box->mu);
  return ready ? 1 : 0;
}

MOONBIT_FFI_EXPORT void linux_gio_async_box_disarm_fd(void *wrapped) {
  linux_gio_async_handle_t *h = (linux_gio_async_handle_t *)wrapped;
  if (h == NULL || h->box == NULL) {
    return;
  }
  pthread_mutex_lock(&h->box->mu);
  h->box->wake_fd = -1;
  pthread_mutex_unlock(&h->box->mu);
}

MOONBIT_FFI_EXPORT void *linux_gio_async_box_take_result(void *wrapped) {
  linux_gio_async_handle_t *h = (linux_gio_async_handle_t *)wrapped;
  if (h == NULL || h->box == NULL) {
    return NULL;
  }
  pthread_mutex_lock(&h->box->mu);
  void *res = h->box->result_obj;
  h->box->result_obj = NULL;
  pthread_mutex_unlock(&h->box->mu);
  return linux_wrap_gobject_full(res);
}

MOONBIT_FFI_EXPORT void *linux_cancellable_new(void) {
  return linux_wrap_gobject_full(g_cancellable_new());
}

MOONBIT_FFI_EXPORT void linux_cancellable_cancel(void *wrapped) {
  void *c = linux_unwrap_gobject(wrapped);
  if (c != NULL) {
    LINUX_GIL_RELEASE_SCOPE;
    g_cancellable_cancel(c);
  }
}

/* --- GList / GSList -> MoonBit FixedArray helpers ----------------------- */
typedef struct {
  void *data;
  void *next;
} linux_list_node_t;

MOONBIT_FFI_EXPORT void *linux_glist_to_gobject_array(void *list,
                                                      int32_t is_slist,
                                                      int32_t elem_transfer_full,
                                                      int32_t free_list) {
  int32_t n = 0;
  for (linux_list_node_t *cur = (linux_list_node_t *)list; cur != NULL;
       cur = (linux_list_node_t *)cur->next) {
    if (cur->data != NULL) {
      n++;
    }
  }
  void **arr = moonbit_make_ref_array_raw(n);
  int32_t idx = 0;
  for (linux_list_node_t *cur = (linux_list_node_t *)list; cur != NULL;
       cur = (linux_list_node_t *)cur->next) {
    if (cur->data != NULL) {
      arr[idx++] = elem_transfer_full ? linux_wrap_gobject_full(cur->data)
                                      : linux_wrap_gobject_none(cur->data);
    }
  }
  if (free_list && list != NULL) {
    if (is_slist) {
      g_slist_free(list);
    } else {
      g_list_free(list);
    }
  }
  return arr;
}

MOONBIT_FFI_EXPORT void *linux_glist_to_string_array(void *list,
                                                     int32_t is_slist,
                                                     int32_t elem_transfer_full,
                                                     int32_t free_list) {
  int32_t n = 0;
  for (linux_list_node_t *cur = (linux_list_node_t *)list; cur != NULL;
       cur = (linux_list_node_t *)cur->next) {
    n++;
  }
  void **arr = moonbit_make_ref_array_raw(n);
  int32_t idx = 0;
  for (linux_list_node_t *cur = (linux_list_node_t *)list; cur != NULL;
       cur = (linux_list_node_t *)cur->next) {
    arr[idx++] = linux_utf8_to_string_nonnull((const char *)cur->data,
                                             elem_transfer_full);
  }
  if (free_list && list != NULL) {
    if (is_slist) {
      g_slist_free(list);
    } else {
      g_list_free(list);
    }
  }
  return arr;
}

/* --- GValue ABI bridge for subclass.c ----------------------------------- */
void linux_value_set_string_val(void *gvalue, const char *s) {
  g_value_set_string(gvalue, s);
}
void linux_value_set_int_val(void *gvalue, int32_t v) {
  g_value_set_int(gvalue, v);
}
void linux_value_set_int64_val(void *gvalue, int64_t v) {
  g_value_set_int64(gvalue, v);
}
void linux_value_set_uint_val(void *gvalue, uint32_t v) {
  g_value_set_uint(gvalue, v);
}
void linux_value_set_bool_val(void *gvalue, int32_t v) {
  g_value_set_boolean(gvalue, v ? 1 : 0);
}
void linux_value_set_float_val(void *gvalue, float v) {
  g_value_set_float(gvalue, v);
}
void linux_value_set_double_val(void *gvalue, double v) {
  g_value_set_double(gvalue, v);
}
void linux_value_set_object_val(void *gvalue, void *obj) {
  g_value_set_object(gvalue, obj);
}
void linux_value_set_boxed_val(void *gvalue, const void *boxed) {
  g_value_set_boxed(gvalue, boxed);
}
void linux_value_set_enum_val(void *gvalue, int32_t v) {
  g_value_set_enum(gvalue, v);
}
void linux_value_set_flags_val(void *gvalue, uint32_t v) {
  g_value_set_flags(gvalue, v);
}
void linux_value_set_variant_val(void *gvalue, void *variant) {
  g_value_set_variant(gvalue, variant);
}
const char *linux_value_get_string_val(const void *gvalue) {
  return g_value_get_string(gvalue);
}
int32_t linux_value_get_int_val(const void *gvalue) {
  return g_value_get_int(gvalue);
}
int64_t linux_value_get_int64_val(const void *gvalue) {
  return g_value_get_int64(gvalue);
}
uint32_t linux_value_get_uint_val(const void *gvalue) {
  return g_value_get_uint(gvalue);
}
int32_t linux_value_get_bool_val(const void *gvalue) {
  return g_value_get_boolean(gvalue) ? 1 : 0;
}
float linux_value_get_float_val(const void *gvalue) {
  return g_value_get_float(gvalue);
}
double linux_value_get_double_val(const void *gvalue) {
  return g_value_get_double(gvalue);
}
void *linux_value_get_object_val(const void *gvalue) {
  return g_value_get_object(gvalue);
}
void *linux_value_get_boxed_val(const void *gvalue) {
  return g_value_get_boxed(gvalue);
}
int32_t linux_value_get_enum_val(const void *gvalue) {
  return g_value_get_enum(gvalue);
}
uint32_t linux_value_get_flags_val(const void *gvalue) {
  return g_value_get_flags(gvalue);
}
void *linux_value_get_variant_val(const void *gvalue) {
  return g_value_get_variant(gvalue);
}

MOONBIT_FFI_EXPORT void linux_signal_emit_gvalues(void *wrapped,
                                                  moonbit_string_t name,
                                                  void *params_arr,
                                                  void *ret_gval_wrapped) {
  void *obj = linux_unwrap_gobject(wrapped);
  LINUX_STR_TMP(n, name);
  if (obj != NULL && n != NULL) {
    size_t gt = ((const size_t **)obj)[0][0];
    unsigned sig_id = g_signal_lookup(n, (linux_gtype_t)gt);
    if (sig_id != 0) {
      int32_t np = params_arr != NULL ? Moonbit_array_length(params_arr) : 0;
      if (np < 0) np = 0;
      void **pboxes = (void **)params_arr;
      linux_value_t *args =
          (linux_value_t *)calloc((size_t)(np + 1), sizeof(linux_value_t));
      if (args == NULL) {
        return;
      }
      g_value_init(&args[0], (linux_gtype_t)gt);
      g_value_set_object(&args[0], obj);
      for (int32_t i = 0; i < np; i++) {
        void *pv = linux_unwrap_boxed(pboxes[i]);
        if (pv != NULL && *(const size_t *)pv != 0) {
          g_value_init(&args[i + 1], *(const size_t *)pv);
          g_value_copy(pv, &args[i + 1]);
        }
      }
      void *rv = linux_unwrap_boxed(ret_gval_wrapped);
      {
        LINUX_GIL_RELEASE_SCOPE;
        g_signal_emitv(args, sig_id, 0, rv);
      }
      for (int32_t i = 0; i <= np; i++) {
        if (*(const size_t *)&args[i] != 0) {
          g_value_unset(&args[i]);
        }
      }
      free(args);
    }
  }
}

/* --- NativeAsyncStream (thread-safe C MPSC queue -> MoonBit async) ------ */
typedef struct linux_stream_node {
  int64_t val;
  void *obj; /* +1 GObject* if non-NULL */
  struct linux_stream_node *next;
} linux_stream_node_t;

struct linux_async_stream_box {
  pthread_mutex_t mu;
  _Atomic int refs;
  int closed;
  linux_stream_node_t *head;
  linux_stream_node_t *tail;
};

typedef struct {
  linux_async_stream_box_t *box;
} linux_async_stream_handle_t;

static void linux_async_stream_drop_internal(linux_async_stream_box_t *b,
                                             int defer_unref) {
  if (b == NULL) {
    return;
  }
  if (atomic_fetch_sub_explicit(&b->refs, 1, memory_order_acq_rel) == 1) {
    linux_stream_node_t *cur = b->head;
    b->head = NULL;
    b->tail = NULL;
    pthread_mutex_destroy(&b->mu);
    free(b);
    while (cur != NULL) {
      linux_stream_node_t *next = cur->next;
      void *obj = cur->obj;
      free(cur);
      if (obj != NULL) {
        if (defer_unref || LINUX_GIL_HELD()) {
          linux_defer_native_release(obj, 0, NULL, LINUX_DEFER_REL_GOBJECT);
        } else {
          g_object_unref(obj);
        }
      }
      cur = next;
    }
  }
}

void linux_async_stream_drop_raw(linux_async_stream_box_t *b) {
  linux_async_stream_drop_internal(b, 0);
}

static void linux_async_stream_finalize(void *p) {
  linux_async_stream_handle_t *h = (linux_async_stream_handle_t *)p;
  if (h->box != NULL) {
    linux_async_stream_box_t *b = h->box;
    h->box = NULL;
    linux_async_stream_drop_internal(b, 1);
  }
}

MOONBIT_FFI_EXPORT void *linux_async_stream_new(void) {
  LINUX_GIL_HOLD_SCOPE;
  linux_async_stream_box_t *b =
      (linux_async_stream_box_t *)calloc(1, sizeof(linux_async_stream_box_t));
  pthread_mutex_init(&b->mu, NULL);
  atomic_init(&b->refs, 1);
  b->closed = 0;
  b->head = NULL;
  b->tail = NULL;
  linux_async_stream_handle_t *h =
      (linux_async_stream_handle_t *)moonbit_make_external_object(
          linux_async_stream_finalize, sizeof(linux_async_stream_handle_t));
  h->box = b;
  return h;
}

linux_async_stream_box_t *linux_async_stream_retain_raw(void *wrapped) {
  linux_async_stream_handle_t *h = (linux_async_stream_handle_t *)wrapped;
  if (h == NULL || h->box == NULL) {
    return NULL;
  }
  atomic_fetch_add(&h->box->refs, 1);
  return h->box;
}

int32_t linux_async_stream_push_i64_raw(linux_async_stream_box_t *b,
                                        int64_t val) {
  if (b == NULL) {
    return -1;
  }
  linux_stream_node_t *n =
      (linux_stream_node_t *)calloc(1, sizeof(linux_stream_node_t));
  n->val = val;
  n->obj = NULL;
  n->next = NULL;
  pthread_mutex_lock(&b->mu);
  if (b->closed) {
    pthread_mutex_unlock(&b->mu);
    free(n);
    return -1;
  }
  if (b->tail != NULL) {
    b->tail->next = n;
  } else {
    b->head = n;
  }
  b->tail = n;
  pthread_mutex_unlock(&b->mu);
  linux_async_signal_notify();
  return 0;
}

int32_t linux_async_stream_push_gobject_raw(linux_async_stream_box_t *b,
                                            void *obj) {
  if (b == NULL) {
    return -1;
  }
  void *held = obj != NULL ? g_object_ref(obj) : NULL;
  linux_stream_node_t *n =
      (linux_stream_node_t *)calloc(1, sizeof(linux_stream_node_t));
  n->val = 0;
  n->obj = held;
  n->next = NULL;
  pthread_mutex_lock(&b->mu);
  if (b->closed) {
    pthread_mutex_unlock(&b->mu);
    if (held != NULL) {
      g_object_unref(held);
    }
    free(n);
    return -1;
  }
  if (b->tail != NULL) {
    b->tail->next = n;
  } else {
    b->head = n;
  }
  b->tail = n;
  pthread_mutex_unlock(&b->mu);
  linux_async_signal_notify();
  return 0;
}

void linux_async_stream_close_raw(linux_async_stream_box_t *b) {
  if (b == NULL) {
    return;
  }
  pthread_mutex_lock(&b->mu);
  b->closed = 1;
  pthread_mutex_unlock(&b->mu);
  linux_async_signal_notify();
}

MOONBIT_FFI_EXPORT int32_t linux_async_stream_push_i64(void *wrapped,
                                                       int64_t val) {
  linux_async_stream_handle_t *h = (linux_async_stream_handle_t *)wrapped;
  if (h == NULL || h->box == NULL) {
    return -1;
  }
  linux_async_stream_box_t *box = h->box;
  LINUX_GIL_RELEASE_SCOPE;
  return linux_async_stream_push_i64_raw(box, val);
}

MOONBIT_FFI_EXPORT int32_t linux_async_stream_push_gobject(void *wrapped,
                                                           void *obj_h) {
  linux_async_stream_handle_t *h = (linux_async_stream_handle_t *)wrapped;
  if (h == NULL || h->box == NULL) {
    return -1;
  }
  linux_async_stream_box_t *box = h->box;
  void *obj = linux_unwrap_gobject(obj_h);
  LINUX_GIL_RELEASE_SCOPE;
  return linux_async_stream_push_gobject_raw(box, obj);
}

MOONBIT_FFI_EXPORT void linux_async_stream_close(void *wrapped) {
  linux_async_stream_handle_t *h = (linux_async_stream_handle_t *)wrapped;
  if (h == NULL || h->box == NULL) {
    return;
  }
  linux_async_stream_box_t *box = h->box;
  LINUX_GIL_RELEASE_SCOPE;
  linux_async_stream_close_raw(box);
}

MOONBIT_FFI_EXPORT int32_t linux_async_stream_has_pending(void *wrapped) {
  linux_async_stream_handle_t *h = (linux_async_stream_handle_t *)wrapped;
  if (h == NULL || h->box == NULL) {
    return 1;
  }
  pthread_mutex_lock(&h->box->mu);
  int ready = (h->box->head != NULL || h->box->closed) ? 1 : 0;
  pthread_mutex_unlock(&h->box->mu);
  return ready;
}

/* Returns: 1 = popped into out[0], 0 = open & empty, -1 = closed & empty. */
MOONBIT_FFI_EXPORT int32_t linux_async_stream_try_pop_i64(void *wrapped,
                                                          int64_t *out_val) {
  linux_async_stream_handle_t *h = (linux_async_stream_handle_t *)wrapped;
  if (h == NULL || h->box == NULL) {
    return -1;
  }
  linux_async_stream_box_t *b = h->box;
  pthread_mutex_lock(&b->mu);
  linux_stream_node_t *n = b->head;
  if (n != NULL) {
    b->head = n->next;
    if (b->head == NULL) {
      b->tail = NULL;
    }
    pthread_mutex_unlock(&b->mu);
    if (out_val != NULL && Moonbit_array_length(out_val) >= 1) {
      *out_val = n->val;
    }
    if (n->obj != NULL) {
      linux_release_gobject_gil_safe(n->obj);
    }
    free(n);
    return 1;
  }
  int closed = b->closed;
  pthread_mutex_unlock(&b->mu);
  return closed ? -1 : 0;
}

/* out_state[0]: 1 = popped GObject, 0 = open & empty, -1 = closed & empty. */
MOONBIT_FFI_EXPORT void *linux_async_stream_try_pop_gobject(
    void *wrapped, int32_t *out_state) {
  int has_out = (out_state != NULL && Moonbit_array_length(out_state) >= 1);
  linux_async_stream_handle_t *h = (linux_async_stream_handle_t *)wrapped;
  if (h == NULL || h->box == NULL) {
    if (has_out) {
      *out_state = -1;
    }
    return NULL;
  }
  linux_async_stream_box_t *b = h->box;
  pthread_mutex_lock(&b->mu);
  linux_stream_node_t *n = b->head;
  if (n != NULL) {
    b->head = n->next;
    if (b->head == NULL) {
      b->tail = NULL;
    }
    pthread_mutex_unlock(&b->mu);
    void *obj = n->obj;
    free(n);
    if (has_out) {
      *out_state = 1;
    }
    return linux_wrap_gobject_full(obj);
  }
  int closed = b->closed;
  pthread_mutex_unlock(&b->mu);
  if (has_out) {
    *out_state = closed ? -1 : 0;
  }
  return NULL;
}

/* --- Lock-free MainLoopWaker -------------------------------------------- */
struct linux_waker_state {
  _Atomic int32_t refs;
  _Atomic int32_t active;
  _Atomic int32_t pending;
  void *invoke;
  _Atomic(void *) box;
};

typedef struct {
  _Atomic(linux_waker_state_t *) state;
} linux_waker_handle_t;

static int linux_waker_state_try_retain(linux_waker_state_t *s) {
  if (s == NULL) {
    return 0;
  }
  int32_t cur = atomic_load_explicit(&s->refs, memory_order_acquire);
  while (cur > 0) {
    if (atomic_compare_exchange_weak_explicit(
            &s->refs, &cur, cur + 1, memory_order_acq_rel,
            memory_order_acquire)) {
      return 1;
    }
  }
  return 0;
}

static void linux_waker_state_unref(void *data) {
  linux_waker_state_t *s = (linux_waker_state_t *)data;
  if (s == NULL) {
    return;
  }
  if (atomic_fetch_sub_explicit(&s->refs, 1, memory_order_acq_rel) == 1) {
    void *box = atomic_exchange_explicit(&s->box, NULL, memory_order_acq_rel);
    if (box != NULL) {
      atomic_fetch_sub(&linux_live_closures_n, 1);
      linux_release_mbt_ptr(box);
    }
    free(s);
  }
}

static void linux_waker_release_box_under_gil(linux_waker_state_t *s) {
  void *box = NULL;
  {
    LINUX_GIL_HOLD_SCOPE;
    box = atomic_exchange_explicit(&s->box, NULL, memory_order_acq_rel);
  }
  if (box != NULL) {
    atomic_fetch_sub(&linux_live_closures_n, 1);
    linux_release_mbt_ptr(box);
  }
}

static void linux_waker_deferred_dispose(void *raw) {
  linux_waker_state_t *s = (linux_waker_state_t *)raw;
  if (s == NULL) {
    return;
  }
  atomic_store_explicit(&s->active, 0, memory_order_release);
  atomic_store_explicit(&s->pending, 0, memory_order_release);
  linux_waker_release_box_under_gil(s);
  linux_waker_state_unref(s);
}

static void linux_waker_close_state(linux_waker_state_t *s) {
  if (s == NULL) {
    return;
  }
  if (atomic_exchange_explicit(&s->active, 0, memory_order_acq_rel) != 1) {
    return;
  }
  atomic_store_explicit(&s->pending, 0, memory_order_release);
  linux_waker_release_box_under_gil(s);
}

static void linux_waker_handle_finalize(void *wrapped) {
  linux_waker_handle_t *h = (linux_waker_handle_t *)wrapped;
  if (h == NULL) {
    return;
  }
  linux_waker_state_t *s =
      atomic_exchange_explicit(&h->state, NULL, memory_order_acq_rel);
  if (s != NULL) {
    /* Never release the GIL or synchronously decref `box` inside a GC
     * finalizer. Mark inactive and defer disposal. */
    atomic_store_explicit(&s->active, 0, memory_order_release);
    atomic_store_explicit(&s->pending, 0, memory_order_release);
    linux_defer_native_release(s, 0, NULL, LINUX_DEFER_REL_WAKER);
  }
}

static int linux_waker_idle_cb(void *data) {
  linux_waker_state_t *s = (linux_waker_state_t *)data;
  if (s == NULL ||
      atomic_load_explicit(&s->active, memory_order_acquire) != 1) {
    return 0;
  }
  atomic_store_explicit(&s->pending, 0, memory_order_release);
  linux_main_only_check("MainLoopWaker");
  LINUX_GIL_HOLD_SCOPE;
  if (atomic_load_explicit(&s->active, memory_order_acquire) != 1) {
    return 0;
  }
  void *box = atomic_load_explicit(&s->box, memory_order_acquire);
  if (box == NULL) {
    return 0;
  }
  moonbit_incref(box);
  ((void (*)(void *))s->invoke)(box);
  moonbit_decref(box);
  return 0; /* G_SOURCE_REMOVE */
}

/* MainLoopWaker is zero-GIL (mbt-objc2 0.9.1 / mbt-win32 alignment): waking
 * (linux_waker_wake_raw) only flips an atomic and calls g_idle_add_full, never
 * touching the MoonBit heap/RC, and linux_waker_idle_cb runs on the default
 * GMainContext (home thread, MainOnly-checked). The boxed handler is only
 * incref'd/decref'd under the GIL on MoonBit threads, or handed to
 * linux_release_mbt_ptr which defers off-home decrefs. So creating a waker
 * registers NO GIL source. */
MOONBIT_FFI_EXPORT void *linux_waker_new(void *invoke, void *box) {
  LINUX_GIL_HOLD_SCOPE;
  linux_waker_state_t *s =
      (linux_waker_state_t *)calloc(1, sizeof(linux_waker_state_t));
  atomic_init(&s->refs, 1);
  atomic_init(&s->active, 1);
  atomic_init(&s->pending, 0);
  s->invoke = invoke;
  moonbit_incref(box);
  atomic_init(&s->box, box);
  atomic_fetch_add(&linux_live_closures_n, 1);
  linux_waker_handle_t *h =
      (linux_waker_handle_t *)moonbit_make_external_object(
          linux_waker_handle_finalize, sizeof(linux_waker_handle_t));
  atomic_init(&h->state, s);
  return h;
}

/* Retain a cross-thread raw waker handle from a GC-managed MainLoopWaker. */
MOONBIT_FFI_EXPORT void *linux_waker_retain_raw(void *wrapped) {
  linux_waker_handle_t *h = (linux_waker_handle_t *)wrapped;
  if (h == NULL) {
    return NULL;
  }
  linux_waker_state_t *s = atomic_load_explicit(&h->state, memory_order_acquire);
  return linux_waker_state_try_retain(s) ? (void *)s : NULL;
}

MOONBIT_FFI_EXPORT void *linux_waker_try_retain_raw(void *raw_waker) {
  linux_waker_state_t *s = (linux_waker_state_t *)raw_waker;
  return linux_waker_state_try_retain(s) ? raw_waker : NULL;
}

MOONBIT_FFI_EXPORT void linux_waker_release_raw(void *raw_waker) {
  linux_waker_state_unref(raw_waker);
}

/* Lock-free, zero-GIL, zero-MoonBit-GC wakeup safe from any foreign thread
 * holding a retained raw waker handle (`linux_waker_retain_raw`). */
MOONBIT_FFI_EXPORT void linux_waker_wake_raw(void *raw_waker) {
  linux_waker_state_t *s = (linux_waker_state_t *)raw_waker;
  if (s == NULL ||
      atomic_load_explicit(&s->active, memory_order_acquire) != 1) {
    return;
  }
  int32_t expected = 0;
  if (atomic_compare_exchange_strong_explicit(
          &s->pending, &expected, 1, memory_order_acq_rel,
          memory_order_acquire)) {
    if (atomic_load_explicit(&s->active, memory_order_acquire) != 1) {
      atomic_store_explicit(&s->pending, 0, memory_order_release);
      return;
    }
    if (!linux_waker_state_try_retain(s)) {
      atomic_store_explicit(&s->pending, 0, memory_order_release);
      return;
    }
    /* G_PRIORITY_HIGH_IDLE = 100 */
    if (g_idle_add_full(100, linux_waker_idle_cb, s, linux_waker_state_unref) ==
        0) {
      atomic_store_explicit(&s->pending, 0, memory_order_release);
      linux_waker_state_unref(s);
    }
  }
}

/* Address of `void linux_waker_wake_raw(void *raw_waker)`: matches the
 * `void (*)(void *)` ABI of hermes `mbt_hermes_set_wakeup_raw` and other
 * pure-C wakeup hooks (user data = a `linux_waker_retain_raw` handle). */
MOONBIT_FFI_EXPORT uint64_t linux_waker_wake_raw_fn_addr(void) {
  return (uint64_t)(uintptr_t)&linux_waker_wake_raw;
}

MOONBIT_FFI_EXPORT uint64_t linux_waker_retain_raw_addr(void *wrapped) {
  return (uint64_t)(uintptr_t)linux_waker_retain_raw(wrapped);
}

MOONBIT_FFI_EXPORT void linux_waker_wake_raw_addr(uint64_t raw_addr) {
  linux_waker_wake_raw((void *)(uintptr_t)raw_addr);
}

MOONBIT_FFI_EXPORT void linux_waker_release_raw_addr(uint64_t raw_addr) {
  linux_waker_release_raw((void *)(uintptr_t)raw_addr);
}

MOONBIT_FFI_EXPORT void linux_waker_wake(void *wrapped) {
  void *raw = linux_waker_retain_raw(wrapped);
  if (raw == NULL) {
    return;
  }
  linux_waker_wake_raw(raw);
  linux_waker_release_raw(raw);
}

MOONBIT_FFI_EXPORT int32_t linux_waker_is_active(void *wrapped) {
  linux_waker_handle_t *h = (linux_waker_handle_t *)wrapped;
  if (h == NULL) {
    return 0;
  }
  linux_waker_state_t *s = atomic_load_explicit(&h->state, memory_order_acquire);
  if (s == NULL) {
    return 0;
  }
  return atomic_load_explicit(&s->active, memory_order_acquire) == 1 ? 1 : 0;
}

MOONBIT_FFI_EXPORT void linux_waker_close(void *wrapped) {
  void *raw = linux_waker_retain_raw(wrapped);
  if (raw == NULL) {
    return;
  }
  linux_waker_close_state((linux_waker_state_t *)raw);
  linux_waker_release_raw(raw);
}
