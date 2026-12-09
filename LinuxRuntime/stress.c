/*
 * Stress & RSS diagnostic helpers for LinuxRuntime tests and benchmarks.
 */
#include "runtime.h"

#include <errno.h>
#include <fcntl.h>
#include <pthread.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <termios.h>
#include <time.h>
#include <unistd.h>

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

typedef struct {
  void *raw_waker;
  int32_t wakes;
} stress_waker_worker_arg_t;

typedef struct {
  pthread_t *threads;
  stress_waker_worker_arg_t *args;
  int32_t count;
} stress_waker_group_t;

static void *stress_waker_worker(void *arg) {
  stress_waker_worker_arg_t *w = (stress_waker_worker_arg_t *)arg;
  for (int32_t i = 0; i < w->wakes; i++) {
    linux_waker_wake_raw(w->raw_waker);
  }
  linux_waker_release_raw(w->raw_waker);
  return NULL;
}

MOONBIT_FFI_EXPORT uint64_t linux_stress_waker_start_bg(uint64_t raw_addr,
                                                        int32_t threads,
                                                        int32_t wakes) {
  void *raw = (void *)(uintptr_t)raw_addr;
  if (raw == NULL || threads <= 0 || wakes <= 0) {
    return 0;
  }
  stress_waker_group_t *g =
      (stress_waker_group_t *)calloc(1, sizeof(stress_waker_group_t));
  if (g == NULL) {
    return 0;
  }
  g->threads = (pthread_t *)calloc((size_t)threads, sizeof(pthread_t));
  g->args = (stress_waker_worker_arg_t *)calloc(
      (size_t)threads, sizeof(stress_waker_worker_arg_t));
  if (g->threads == NULL || g->args == NULL) {
    free(g->threads);
    free(g->args);
    free(g);
    return 0;
  }
  int32_t started = 0;
  for (int32_t i = 0; i < threads; i++) {
    void *held = linux_waker_try_retain_raw(raw);
    if (held == NULL) {
      break;
    }
    g->args[started].raw_waker = held;
    g->args[started].wakes = wakes;
    if (pthread_create(&g->threads[started], NULL, stress_waker_worker,
                       &g->args[started]) != 0) {
      linux_waker_release_raw(held);
      break;
    }
    started++;
  }
  g->count = started;
  return (uint64_t)(uintptr_t)g;
}

MOONBIT_FFI_EXPORT void linux_stress_waker_join(uint64_t handle) {
  stress_waker_group_t *g = (stress_waker_group_t *)(uintptr_t)handle;
  if (g == NULL) {
    return;
  }
  {
    LINUX_GIL_RELEASE_SCOPE;
    for (int32_t i = 0; i < g->count; i++) {
      pthread_join(g->threads[i], NULL);
    }
  }
  free(g->threads);
  free(g->args);
  free(g);
}

typedef struct {
  int slave_fd;
  pthread_t th;
  int started;
} stress_pty_gil_ctx_t;

static void *stress_pty_gil_worker(void *arg) {
  stress_pty_gil_ctx_t *ctx = (stress_pty_gil_ctx_t *)arg;
  struct timespec ts = {0, 15 * 1000 * 1000};
  nanosleep(&ts, NULL);
  /* Acquire and exercise MoonBit GIL while main thread is blocked inside
   * Posix read(). This would deadlock if Posix did not release the GIL. */
  void *obj = NULL;
  {
    LINUX_GIL_HOLD_SCOPE;
    obj = moonbit_make_external_object(stress_dummy_finalize, 8);
  }
  linux_release_mbt_ptr(obj);
  const char msg[] = "gil-ok";
  size_t off = 0;
  while (off < 6) {
    ssize_t w = write(ctx->slave_fd, msg + off, 6 - off);
    if (w < 0) {
      if (errno == EINTR) continue;
      break;
    }
    if (w == 0) break;
    off += (size_t)w;
  }
  close(ctx->slave_fd);
  ctx->slave_fd = -1;
  return NULL;
}

MOONBIT_FFI_EXPORT uint64_t
linux_stress_pty_gil_write_bg(moonbit_string_t slave_path) {
  LINUX_STR_TMP(cpath, slave_path);
  if (cpath == NULL) {
    return 0;
  }
  int sfd = open(cpath, O_RDWR | O_NOCTTY | O_CLOEXEC);
  if (sfd < 0) {
    return 0;
  }
  struct termios tio;
  if (tcgetattr(sfd, &tio) == 0) {
    tio.c_lflag &= (tcflag_t)~(ECHO | ICANON);
    (void)tcsetattr(sfd, TCSANOW, &tio);
  }
  stress_pty_gil_ctx_t *ctx =
      (stress_pty_gil_ctx_t *)calloc(1, sizeof(stress_pty_gil_ctx_t));
  if (ctx == NULL) {
    close(sfd);
    return 0;
  }
  ctx->slave_fd = sfd;
  if (pthread_create(&ctx->th, NULL, stress_pty_gil_worker, ctx) != 0) {
    close(sfd);
    free(ctx);
    return 0;
  }
  ctx->started = 1;
  return (uint64_t)(uintptr_t)ctx;
}

MOONBIT_FFI_EXPORT void linux_stress_pty_gil_join(uint64_t handle) {
  stress_pty_gil_ctx_t *ctx = (stress_pty_gil_ctx_t *)(uintptr_t)handle;
  if (ctx == NULL) {
    return;
  }
  if (ctx->started) {
    LINUX_GIL_RELEASE_SCOPE;
    pthread_join(ctx->th, NULL);
  }
  if (ctx->slave_fd >= 0) {
    close(ctx->slave_fd);
  }
  free(ctx);
}
/* --- MainOnly / zero-GIL waker probes ------------------------------------ */
typedef struct {
  void (*fn)(void *);
  void *ud;
  int32_t times;
} stress_raw_hook_t;

static void *stress_raw_hook_worker(void *arg) {
  stress_raw_hook_t *h = (stress_raw_hook_t *)arg;
  for (int32_t i = 0; i < h->times; i++) {
    h->fn(h->ud);
  }
  return NULL;
}

/* Invoke a raw `void (*)(void *)` wakeup hook `times` times from a fresh
 * pthread that never enters MoonBit or the GIL (like a hermes wakeup thread). */
MOONBIT_FFI_EXPORT int32_t linux_stress_call_raw_hook_on_thread(
    uint64_t fn_addr, uint64_t user_data, int32_t times) {
  if (fn_addr == 0) {
    return -1;
  }
  stress_raw_hook_t h;
  h.fn = (void (*)(void *))(uintptr_t)fn_addr;
  h.ud = (void *)(uintptr_t)user_data;
  h.times = times;
  pthread_t t;
  if (pthread_create(&t, NULL, stress_raw_hook_worker, &h) != 0) {
    return -1;
  }
  pthread_join(t, NULL);
  return 0;
}

int g_main_context_iteration(void *context, int may_block);

static void *stress_iterate_default_worker(void *arg) {
  int32_t *n = (int32_t *)arg;
  while (g_main_context_iteration(NULL, 0)) {
    *n += 1;
  }
  return NULL;
}

/* Misuse probe: iterate the default GMainContext on a foreign pthread while
 * the home thread is parked in pthread_join (so no MoonBit runs concurrently).
 * MainOnly callbacks dispatched here are counted as affinity violations. */
MOONBIT_FFI_EXPORT int32_t linux_stress_iterate_default_on_thread(void) {
  int32_t n = 0;
  pthread_t t;
  LINUX_GIL_RELEASE_SCOPE; /* let the worker take the GIL if sources > 0 */
  if (pthread_create(&t, NULL, stress_iterate_default_worker, &n) != 0) {
    return -1;
  }
  pthread_join(t, NULL);
  return n;
}
