#ifndef LINUX_RUNTIME_H
#define LINUX_RUNTIME_H

#include <moonbit.h>
#include <stddef.h>
#include <stdint.h>
#include <stdlib.h>

/*
 * Shared ABI of LinuxRuntime. Generated `*.generated.c` stubs do not include
 * this file (the translator repeats these prototypes in each stub, the way the
 * objc2 stubs do), so nothing here may need a glib or gtk header: every glib
 * prototype used anywhere is declared by hand with its stable ABI types
 * (gboolean = int, gsize / GType = size_t, GQuark = uint32_t, gulong =
 * unsigned long).
 */

/* --- MoonBit lock ("GIL") ------------------------------------------------
 * MoonBit's native RC is single-threaded: at most one thread runs MoonBit
 * code at a time. The home thread (the one that loaded the program) holds the
 * lock while it runs MoonBit and releases it around every foreign call
 * (LINUX_GIL_RELEASE_SCOPE) once a foreign-callback source is live (signal
 * handler, idle / timeout source). Callbacks into MoonBit
 * (LINUX_GIL_HOLD_SCOPE) take it on whichever thread they run. Until a source
 * is live the home thread never touches the mutex. */
int32_t linux_gil_release(void);
int32_t linux_gil_leaf_release(void);
void linux_gil_restore(int32_t token);
void linux_gil_restore_ptr(int32_t *token);
int32_t linux_gil_enter(void);
void linux_gil_exit(int32_t acquired);
void linux_gil_exit_ptr(int32_t *acquired);
void linux_gil_source_acquire(void);
void linux_gil_source_release(void);
int32_t linux_is_realtime_thread(void);

#define LINUX_GIL_RELEASE_SCOPE                                                \
  int32_t linux_gil_tok_ __attribute__((cleanup(linux_gil_restore_ptr),        \
                                        unused)) = linux_gil_release()
#define LINUX_GIL_LEAF_SCOPE                                                   \
  int32_t linux_gil_tok_ __attribute__((cleanup(linux_gil_restore_ptr),        \
                                        unused)) = linux_gil_leaf_release()
#define LINUX_GIL_HOLD_SCOPE                                                   \
  int32_t linux_gil_acq_ __attribute__((cleanup(linux_gil_exit_ptr),           \
                                        unused)) = linux_gil_enter()

/* --- GObject / boxed handles -------------------------------------------- */

/* Transfer-full: the caller owns one reference (a floating one is sunk). */
void *linux_wrap_gobject_full(void *obj);
/* Transfer-none: take our own reference (`g_object_ref_sink`). */
void *linux_wrap_gobject_none(void *obj);
/* Transfer-none without sinking floating references (subclass / vfunc hooks). */
void *linux_wrap_gobject_nosink(void *obj);
/* Drain same-thread deferred native releases and cross-thread MoonBit decrefs. */
void linux_drain_deferred_releases(void);
/* Drain any deferred g_object_unref queued specifically for `obj` on this thread
 * (used at the end of GObjectClass::dispose before returning to g_object_unref). */
void linux_drain_deferred_for_object(void *obj);
/* MoonBit GObjectHandle payload -> inner `GObject *` (NULL stays NULL). */
void *linux_unwrap_gobject(void *wrapped);
static inline void *linux_unwrap_gobject_inline(void *wrapped) {
  return wrapped == NULL ? NULL : *(void *const *)wrapped;
}
#ifndef LINUX_NO_INLINE_UNWRAP
#define linux_unwrap_gobject(w) linux_unwrap_gobject_inline(w)
#endif
/* Immortal handle whose inner pointer is NULL (`None` across the C ABI). */
void *linux_null_gobject(void);
int32_t linux_is_null(void *p);

/* Boxed value. `free_fn` wins over `gtype` (g_boxed_free). `copy_fn` wins over
 * g_boxed_copy when a transfer-none value has to be duplicated. */
void *linux_wrap_boxed(void *ptr, size_t gtype, void *copy_fn, void *free_fn,
                       int32_t transfer_full);
void *linux_wrap_boxed_addr(uint64_t addr, size_t gtype, void *copy_fn,
                            void *free_fn, int32_t transfer_full);
void *linux_unwrap_boxed(void *wrapped);
void *linux_null_boxed(void);
void *linux_boxed_alloc0(size_t size);
void linux_boxed_free_gfree(void *ptr);
void linux_disarm_borrowed_boxed(void *wrapped);
char *linux_string_to_gstrdup(moonbit_string_t s);
void **linux_pack_gobject_array(void *arr, int32_t transfer_full, size_t *out_len);
void *linux_pack_boxed_array(void *arr, size_t elem_size, size_t fixed_count, size_t *out_len);
void *linux_f32_array_to_mbt(const float *p, size_t n, int32_t transfer_full);
void *linux_gtype_array_to_mbt(const size_t *p, size_t n, int32_t transfer_full);
void *linux_strv_n_to_mbt(const char *const *p, size_t n, int32_t transfer_mode);

/* --- Strings (MoonBit String is UTF-16LE; GLib is UTF-8) ----------------- */

/* The immortal String standing for `None` / NULL (compared by identity). */
moonbit_string_t linux_null_string(void);
int32_t linux_is_null_string(moonbit_string_t s);
/* malloc'ed (or `stack_buf` when it fits) NUL-terminated UTF-8; NULL for the
 * `None` sentinel. Caller frees only when `ret != stack_buf`. */
char *linux_string_to_utf8_buf(moonbit_string_t s, char *stack_buf,
                               size_t stack_cap);
/* malloc'ed NUL-terminated UTF-8; NULL for the `None` sentinel. Caller frees
 * with `free`. */
char *linux_string_to_utf8(moonbit_string_t s);

typedef struct {
  char *ptr;
  char buf[256];
} linux_str_tmp_t;

static inline void linux_str_tmp_cleanup(linux_str_tmp_t *t) {
  if (t->ptr != NULL && t->ptr != t->buf) {
    free(t->ptr);
  }
}

/* Stack-buffered temporary UTF-8 C string (256-byte stack fast path, automatic
 * cleanup on scope exit when spilled to heap). */
#define LINUX_STR_TMP(name, s)                                                 \
  linux_str_tmp_t name##_tmp_                                                  \
      __attribute__((cleanup(linux_str_tmp_cleanup)));                         \
  name##_tmp_.ptr =                                                            \
      linux_string_to_utf8_buf((s), name##_tmp_.buf, sizeof(name##_tmp_.buf)); \
  char *name = name##_tmp_.ptr
/* UTF-8 -> String; NULL -> the `None` sentinel. `free_after` g_free's `p`. */
moonbit_string_t linux_utf8_to_string(const char *p, int32_t free_after);
moonbit_string_t linux_utf8_to_string_nonnull(const char *p, int32_t free_after);

/* --- Bytes helpers ------------------------------------------------------- */
moonbit_bytes_t linux_null_bytes(void);
const void *linux_bytes_ptr(moonbit_bytes_t b);
size_t linux_bytes_len(moonbit_bytes_t b);
void *linux_fixed_bytes_ptr(void *arr);
size_t linux_fixed_bytes_len(void *arr);

/* --- String arrays (GStrv / char **) ------------------------------------- */
void *linux_null_strv(void);
int32_t linux_is_null_strv(void *arr);
char **linux_strv_from_mbt(void *arr);
void linux_strv_free_temp(char **strv);
void *linux_strv_to_mbt(char **strv, int32_t transfer_mode);
void *linux_strv_to_mbt_nonnull(char **strv, int32_t transfer_mode);

/* --- GError -------------------------------------------------------------- */
void linux_stash_gerror(void *gerror);
int32_t linux_gerror_pending(void);
void linux_gerror_clear(void);

/* --- Closures captured by signal handlers / sources ---------------------- */
typedef struct linux_cb {
  void *invoke;  /* MoonBit FuncRef: (closure, args...) -> ret */
  void *closure; /* MoonBit closure (retained) */
} linux_cb;
linux_cb *linux_cb_new(void *invoke, void *closure);
/* MainOnly variant: no GIL source; only for callbacks that always fire on the
 * default GMainContext (home thread). */
linux_cb *linux_cb_new_main_only(void *invoke, void *closure);
void linux_cb_destroy_notify(void *data);
void *linux_cb_closure(void *data);
void *linux_cb_invoke(void *data);

/* --- GList / GSList helpers ---------------------------------------------- */
void *linux_glist_to_gobject_array(void *list, int32_t is_slist,
                                   int32_t elem_transfer_full,
                                   int32_t free_list);
void *linux_glist_to_string_array(void *list, int32_t is_slist,
                                  int32_t elem_transfer_full,
                                  int32_t free_list);

/* --- GValue / GType helpers used by subclassing -------------------------- */
void linux_value_set_string_val(void *gvalue, const char *s);
void linux_value_set_int_val(void *gvalue, int32_t v);
void linux_value_set_int64_val(void *gvalue, int64_t v);
void linux_value_set_uint_val(void *gvalue, uint32_t v);
void linux_value_set_bool_val(void *gvalue, int32_t v);
void linux_value_set_float_val(void *gvalue, float v);
void linux_value_set_double_val(void *gvalue, double v);
void linux_value_set_object_val(void *gvalue, void *obj);
void linux_value_set_boxed_val(void *gvalue, const void *boxed);
void linux_value_set_enum_val(void *gvalue, int32_t v);
void linux_value_set_flags_val(void *gvalue, uint32_t v);
void linux_value_set_variant_val(void *gvalue, void *variant);
const char *linux_value_get_string_val(const void *gvalue);
int32_t linux_value_get_int_val(const void *gvalue);
int64_t linux_value_get_int64_val(const void *gvalue);
uint32_t linux_value_get_uint_val(const void *gvalue);
int32_t linux_value_get_bool_val(const void *gvalue);
float linux_value_get_float_val(const void *gvalue);
double linux_value_get_double_val(const void *gvalue);
void *linux_value_get_object_val(const void *gvalue);
void *linux_value_get_boxed_val(const void *gvalue);
int32_t linux_value_get_enum_val(const void *gvalue);
uint32_t linux_value_get_flags_val(const void *gvalue);
void *linux_value_get_variant_val(const void *gvalue);

/* --- Thread-safe async notification & MPSC stream ------------------------ */
void linux_async_signal_notify(void);
void linux_glib_driver_set_active(int32_t active);
int32_t linux_glib_driver_is_active(void);
int32_t linux_async_consume_notify(void);
void linux_dispatch_main_once(void *invoke, void *closure);

/* --- Lifecycle-bound signal disconnect ----------------------------------- */
void linux_signal_bind_lifetime(void *source_wrapped, uint64_t handler_id,
                                void *target_wrapped);

typedef struct linux_async_stream_box linux_async_stream_box_t;
linux_async_stream_box_t *linux_async_stream_retain_raw(void *wrapped);
void linux_async_stream_drop_raw(linux_async_stream_box_t *b);
int32_t linux_async_stream_push_i64_raw(linux_async_stream_box_t *b, int64_t val);
int32_t linux_async_stream_push_gobject_raw(linux_async_stream_box_t *b, void *obj);
void linux_async_stream_close_raw(linux_async_stream_box_t *b);

/* Drop a MoonBit reference from any thread (deferred to the home thread). */
void linux_release_mbt_ptr(void *p);

/* Cross-thread refcounted raw MainLoopWaker handle (zero MoonBit GC / GIL). */
typedef struct linux_waker_state linux_waker_state_t;
void *linux_waker_retain_raw(void *wrapped);
void *linux_waker_try_retain_raw(void *raw_waker);
void linux_waker_release_raw(void *raw_waker);
void linux_waker_wake_raw(void *raw_waker);
uint64_t linux_waker_wake_raw_fn_addr(void);
int64_t linux_gil_source_count(void);
int64_t linux_affinity_violations(void);

#endif
