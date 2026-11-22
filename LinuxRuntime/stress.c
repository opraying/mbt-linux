/*
 * Stress & RSS diagnostic helpers for LinuxRuntime tests and benchmarks.
 */
#include "runtime.h"

#include <pthread.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>

#if defined(__APPLE__)
#include <mach/mach.h>
#endif

typedef struct {
  int32_t items;
  int32_t id;
} stress_worker_arg_t;

void g_main_context_wakeup(void *context);
void *g_main_context_default(void);
void *linux_glib_driver_wakeup(void);

static void stress_dummy_finalize(void *p) { (void)p; }

static void *stress_bg_decref_worker(void *arg) {
  stress_worker_arg_t *w = (stress_worker_arg_t *)arg;
  for (int32_t i = 0; i < w->items; i++) {
    void *obj;
    {
      LINUX_GIL_HOLD_SCOPE;
      obj = moonbit_make_external_object(stress_dummy_finalize, 8);
    }
    /* Hand back via the deferred foreign-thread queue (like GTask unref). */
    linux_release_mbt_ptr(obj);
  }
  return NULL;
}

MOONBIT_FFI_EXPORT void linux_stress_bg_decref(int32_t threads,
                                               int32_t items_per_thread) {
  if (threads <= 0 || items_per_thread <= 0) {
    return;
  }
  pthread_t *ts = (pthread_t *)calloc((size_t)threads, sizeof(pthread_t));
  stress_worker_arg_t *args =
      (stress_worker_arg_t *)calloc((size_t)threads, sizeof(stress_worker_arg_t));
  for (int32_t i = 0; i < threads; i++) {
    args[i].items = items_per_thread;
    args[i].id = i;
    pthread_create(&ts[i], NULL, stress_bg_decref_worker, &args[i]);
  }
  {
    LINUX_GIL_RELEASE_SCOPE;
    for (int32_t i = 0; i < threads; i++) {
      pthread_join(ts[i], NULL);
    }
  }
  free(ts);
  free(args);
}

static void *stress_bg_wakeup_worker(void *arg) {
  stress_worker_arg_t *w = (stress_worker_arg_t *)arg;
  for (int32_t i = 0; i < w->items; i++) {
    g_main_context_wakeup(g_main_context_default());
  }
  return NULL;
}

MOONBIT_FFI_EXPORT void linux_stress_bg_wakeup(int32_t threads, int32_t count) {
  if (threads <= 0 || count <= 0) {
    return;
  }
  pthread_t *ts = (pthread_t *)calloc((size_t)threads, sizeof(pthread_t));
  stress_worker_arg_t *args =
      (stress_worker_arg_t *)calloc((size_t)threads, sizeof(stress_worker_arg_t));
  for (int32_t i = 0; i < threads; i++) {
    args[i].items = count;
    args[i].id = i;
    pthread_create(&ts[i], NULL, stress_bg_wakeup_worker, &args[i]);
  }
  {
    LINUX_GIL_RELEASE_SCOPE;
    for (int32_t i = 0; i < threads; i++) {
      pthread_join(ts[i], NULL);
    }
  }
  free(ts);
  free(args);
}

MOONBIT_FFI_EXPORT int64_t linux_current_rss_kb(void) {
#if defined(__APPLE__)
  mach_task_basic_info_data_t info;
  mach_msg_type_number_t count = MACH_TASK_BASIC_INFO_COUNT;
  if (task_info(mach_task_self(), MACH_TASK_BASIC_INFO, (task_info_t)&info,
                &count) == KERN_SUCCESS) {
    return (int64_t)(info.resident_size / 1024);
  }
  return 0;
#else
  FILE *f = fopen("/proc/self/statm", "r");
  if (f == NULL) {
    return 0;
  }
  long total_pages = 0;
  long rss_pages = 0;
  int ok = fscanf(f, "%ld %ld", &total_pages, &rss_pages);
  fclose(f);
  if (ok == 2) {
    return (int64_t)rss_pages * 4LL;
  }
  return 0;
#endif
}

typedef struct {
  linux_async_stream_box_t *box;
  int32_t tid;
  int32_t count;
} stress_stream_arg_t;

static void *stress_stream_worker(void *arg) {
  stress_stream_arg_t *w = (stress_stream_arg_t *)arg;
  for (int32_t i = 0; i < w->count; i++) {
    int64_t v = (int64_t)w->tid * 100000LL + (int64_t)i;
    linux_async_stream_push_i64_raw(w->box, v);
  }
  return NULL;
}

typedef struct {
  linux_async_stream_box_t *box;
  int32_t threads;
  int32_t count;
} stress_stream_coord_t;

static void *stress_stream_coord(void *arg) {
  stress_stream_coord_t *c = (stress_stream_coord_t *)arg;
  pthread_t *ts = (pthread_t *)calloc((size_t)c->threads, sizeof(pthread_t));
  stress_stream_arg_t *args =
      (stress_stream_arg_t *)calloc((size_t)c->threads, sizeof(stress_stream_arg_t));
  for (int32_t i = 0; i < c->threads; i++) {
    args[i].box = c->box;
    args[i].tid = i;
    args[i].count = c->count;
    pthread_create(&ts[i], NULL, stress_stream_worker, &args[i]);
  }
  for (int32_t i = 0; i < c->threads; i++) {
    pthread_join(ts[i], NULL);
  }
  linux_async_stream_close_raw(c->box);
  linux_async_stream_drop_raw(c->box);
  free(ts);
  free(args);
  free(c);
  return NULL;
}

/* Spawns a detached coordinator thread that spawns `threads` producers pushing
 * `count` int64 values each, then closes the stream. Touches zero MoonBit RC. */
MOONBIT_FFI_EXPORT void linux_stress_push_stream_bg(void *stream_h,
                                                    int32_t threads,
                                                    int32_t count) {
  linux_async_stream_box_t *box = linux_async_stream_retain_raw(stream_h);
  if (box == NULL) {
    return;
  }
  stress_stream_coord_t *c =
      (stress_stream_coord_t *)calloc(1, sizeof(stress_stream_coord_t));
  c->box = box;
  c->threads = threads;
  c->count = count;
  pthread_t coord;
  if (pthread_create(&coord, NULL, stress_stream_coord, c) == 0) {
    pthread_detach(coord);
  } else {
    linux_async_stream_close_raw(box);
    linux_async_stream_drop_raw(box);
    free(c);
  }
}
