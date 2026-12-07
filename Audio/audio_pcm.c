/*
 * Lazy dlopen/dlsym native float32 interleaved PCM audio output stream for
 * Linux AudioContext backends (ZERO -lpulse / -lasound / -lpipewire link flags,
 * ZERO system audio headers, ZERO extra DT_NEEDED on headless/non-audio ELF).
 *
 * Backend probe order (all lazy via dlopen + pthread_once):
 *   1. PulseAudio simple API (libpulse-simple.so.0 — also served natively by
 *      PipeWire via pipewire-pulse on modern Linux desktops)
 *   2. ALSA PCM (libasound.so.2)
 *   3. Clock-paced headless NullSink (for CI / headless containers / macOS
 *      host tests when allow_null_fallback != 0)
 */
#define _GNU_SOURCE
#include <dlfcn.h>
#include <errno.h>
#include <moonbit.h>
#include <pthread.h>
#include <stdatomic.h>
#include <stddef.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>

#include "../LinuxRuntime/runtime.h"

/* Stream states */
#define MBT_AUDIO_STATE_SUSPENDED 0
#define MBT_AUDIO_STATE_RUNNING 1
#define MBT_AUDIO_STATE_CLOSED 2

/* Backends */
#define MBT_AUDIO_BACKEND_AUTO 0
#define MBT_AUDIO_BACKEND_PULSE 1
#define MBT_AUDIO_BACKEND_ALSA 2
#define MBT_AUDIO_BACKEND_NULL 3

/* PulseAudio ABI-stable types */
#define MBT_PA_STREAM_PLAYBACK 1
#define MBT_PA_STREAM_RECORD 2
#define MBT_PA_SAMPLE_FLOAT32LE 5

/* ALSA ABI-stable constants */
#define MBT_SND_PCM_STREAM_PLAYBACK 0
#define MBT_SND_PCM_STREAM_CAPTURE 1

typedef struct {
  int32_t format;
  uint32_t rate;
  uint8_t channels;
} mbt_pa_sample_spec_t;

typedef struct {
  uint32_t maxlength;
  uint32_t tlength;
  uint32_t prebuf;
  uint32_t minreq;
  uint32_t fragsize;
} mbt_pa_buffer_attr_t;

typedef struct {
  int pulse_ready;
  void *pulse_lib;
  void *(*pa_simple_new)(const char *server, const char *name, int dir,
                         const char *dev, const char *stream_name,
                         const mbt_pa_sample_spec_t *ss, const void *map,
                         const mbt_pa_buffer_attr_t *attr, int *error);
  int (*pa_simple_write)(void *s, const void *data, size_t bytes, int *error);
  int (*pa_simple_read)(void *s, void *data, size_t bytes, int *error);
  int (*pa_simple_drain)(void *s, int *error);
  int (*pa_simple_flush)(void *s, int *error);
  uint64_t (*pa_simple_get_latency)(void *s, int *error);
  void (*pa_simple_free)(void *s);

  int alsa_ready;
  void *alsa_lib;
  int (*snd_pcm_open)(void **pcm, const char *name, int stream, int mode);
  int (*snd_pcm_set_params)(void *pcm, int format, int access,
                            unsigned int channels, unsigned int rate,
                            int soft_resample, unsigned int latency);
  long (*snd_pcm_writei)(void *pcm, const void *buffer, unsigned long size);
  long (*snd_pcm_readi)(void *pcm, void *buffer, unsigned long size);
  int (*snd_pcm_prepare)(void *pcm);
  int (*snd_pcm_drop)(void *pcm);
  int (*snd_pcm_close)(void *pcm);
} mbt_audio_dl_t;

static mbt_audio_dl_t s_dl;
static pthread_once_t s_dl_once = PTHREAD_ONCE_INIT;

static void *mbt_dlopen_any(const char *const *names, size_t count) {
  for (size_t i = 0; i < count; i++) {
    (void)dlerror();
    void *h = dlopen(names[i], RTLD_LAZY | RTLD_LOCAL);
    if (h != NULL) {
      return h;
    }
  }
  return NULL;
}

static void mbt_audio_dl_init_once(void) {
  static const char *const pulse_names[] = {
      "libpulse-simple.so.0",
      "libpulse-simple.so",
      "/usr/lib/aarch64-linux-gnu/libpulse-simple.so.0",
      "/usr/lib/x86_64-linux-gnu/libpulse-simple.so.0",
      "/lib/aarch64-linux-gnu/libpulse-simple.so.0",
      "/lib/x86_64-linux-gnu/libpulse-simple.so.0",
  };
  void *plib = mbt_dlopen_any(pulse_names,
                              sizeof(pulse_names) / sizeof(pulse_names[0]));
  if (plib != NULL) {
    s_dl.pulse_lib = plib;
    s_dl.pa_simple_new = dlsym(plib, "pa_simple_new");
    s_dl.pa_simple_write = dlsym(plib, "pa_simple_write");
    s_dl.pa_simple_read = dlsym(plib, "pa_simple_read");
    s_dl.pa_simple_drain = dlsym(plib, "pa_simple_drain");
    s_dl.pa_simple_flush = dlsym(plib, "pa_simple_flush");
    s_dl.pa_simple_get_latency = dlsym(plib, "pa_simple_get_latency");
    s_dl.pa_simple_free = dlsym(plib, "pa_simple_free");
    if (s_dl.pa_simple_new != NULL && s_dl.pa_simple_write != NULL &&
        s_dl.pa_simple_flush != NULL && s_dl.pa_simple_free != NULL) {
      s_dl.pulse_ready = 1;
    }
  }

  static const char *const alsa_names[] = {
      "libasound.so.2",
      "libasound.so",
      "/usr/lib/aarch64-linux-gnu/libasound.so.2",
      "/usr/lib/x86_64-linux-gnu/libasound.so.2",
      "/lib/aarch64-linux-gnu/libasound.so.2",
      "/lib/x86_64-linux-gnu/libasound.so.2",
  };
  void *alib = mbt_dlopen_any(alsa_names,
                              sizeof(alsa_names) / sizeof(alsa_names[0]));
  if (alib != NULL) {
    s_dl.alsa_lib = alib;
    s_dl.snd_pcm_open = dlsym(alib, "snd_pcm_open");
    s_dl.snd_pcm_set_params = dlsym(alib, "snd_pcm_set_params");
    s_dl.snd_pcm_writei = dlsym(alib, "snd_pcm_writei");
    s_dl.snd_pcm_readi = dlsym(alib, "snd_pcm_readi");
    s_dl.snd_pcm_prepare = dlsym(alib, "snd_pcm_prepare");
    s_dl.snd_pcm_drop = dlsym(alib, "snd_pcm_drop");
    s_dl.snd_pcm_close = dlsym(alib, "snd_pcm_close");
    if (s_dl.snd_pcm_open != NULL && s_dl.snd_pcm_set_params != NULL &&
        s_dl.snd_pcm_writei != NULL && s_dl.snd_pcm_prepare != NULL &&
        s_dl.snd_pcm_drop != NULL && s_dl.snd_pcm_close != NULL) {
      s_dl.alsa_ready = 1;
    }
  }
}

static void mbt_audio_ensure_dl(void) {
  pthread_once(&s_dl_once, mbt_audio_dl_init_once);
}

/* Thread-local last error message */
static _Thread_local char s_last_err[256] = {0};

static void mbt_audio_set_err(const char *msg) {
  if (msg == NULL) {
    s_last_err[0] = '\0';
  } else {
    snprintf(s_last_err, sizeof(s_last_err), "%s", msg);
  }
}

typedef struct {
  _Atomic int32_t refs;
  _Atomic int32_t torn_down;
  pthread_mutex_t ctrl_mu;
  pthread_mutex_t mu;
  pthread_cond_t cond;
  pthread_t thread;
  int thread_started;

  int32_t sample_rate;
  int32_t channels;
  uint32_t cap_frames;
  uint32_t period_frames;

  float *ring;
  uint32_t read_pos;
  uint32_t write_pos;
  uint32_t buffered_frames;

  int32_t state;
  int32_t backend;
  int32_t flush_requested;

  void *pa_handle;
  void *alsa_handle;

  uint64_t written_frames;
  uint64_t played_frames;
  uint64_t underruns;
  uint64_t last_latency_us;
} mbt_audio_stream_t;

typedef struct {
  mbt_audio_stream_t *stream;
} mbt_audio_box_t;

typedef struct mbt_audio_input mbt_audio_input_t;

static void mbt_audio_stream_teardown_nogil(mbt_audio_stream_t *st);
static void mbt_audio_stream_release(mbt_audio_stream_t *st);
static void mbt_audio_input_teardown_nogil(mbt_audio_input_t *st);
static void mbt_audio_input_release(mbt_audio_input_t *st);

/* Background async dispose worker for unclosed GC-finalized output & input
 * streams so GC finalizers never release the GIL or call pthread_join. */
typedef struct mbt_audio_dispose_node {
  int is_input;
  void *inner;
  struct mbt_audio_dispose_node *next;
} mbt_audio_dispose_node_t;

static pthread_mutex_t s_audio_dispose_mu = PTHREAD_MUTEX_INITIALIZER;
static pthread_cond_t s_audio_dispose_cv = PTHREAD_COND_INITIALIZER;
static mbt_audio_dispose_node_t *s_audio_dispose_head = NULL;
static mbt_audio_dispose_node_t *s_audio_dispose_tail = NULL;
static pthread_t s_audio_dispose_thread;
static int s_audio_dispose_started = 0;
static int s_audio_dispose_shutdown = 0;

static void *mbt_audio_dispose_worker(void *arg) {
  (void)arg;
  for (;;) {
    pthread_mutex_lock(&s_audio_dispose_mu);
    while (s_audio_dispose_head == NULL && !s_audio_dispose_shutdown) {
      pthread_cond_wait(&s_audio_dispose_cv, &s_audio_dispose_mu);
    }
    mbt_audio_dispose_node_t *node = s_audio_dispose_head;
    if (node != NULL) {
      s_audio_dispose_head = node->next;
      if (s_audio_dispose_head == NULL) {
        s_audio_dispose_tail = NULL;
      }
    } else if (s_audio_dispose_shutdown) {
      pthread_mutex_unlock(&s_audio_dispose_mu);
      break;
    }
    pthread_mutex_unlock(&s_audio_dispose_mu);

    if (node != NULL) {
      if (node->is_input) {
        mbt_audio_input_t *in = (mbt_audio_input_t *)node->inner;
        mbt_audio_input_teardown_nogil(in);
        mbt_audio_input_release(in);
      } else {
        mbt_audio_stream_t *st = (mbt_audio_stream_t *)node->inner;
        mbt_audio_stream_teardown_nogil(st);
        mbt_audio_stream_release(st);
      }
      free(node);
    }
  }
  return NULL;
}

__attribute__((destructor)) static void mbt_audio_dispose_fini(void) {
  pthread_mutex_lock(&s_audio_dispose_mu);
  s_audio_dispose_shutdown = 1;
  int started = s_audio_dispose_started;
  s_audio_dispose_started = 0;
  pthread_cond_broadcast(&s_audio_dispose_cv);
  pthread_mutex_unlock(&s_audio_dispose_mu);
  if (started) {
    pthread_join(s_audio_dispose_thread, NULL);
  }
}

static void mbt_audio_dispose_enqueue(int is_input, void *inner) {
  mbt_audio_dispose_node_t *node =
      (mbt_audio_dispose_node_t *)malloc(sizeof(mbt_audio_dispose_node_t));
  pthread_mutex_lock(&s_audio_dispose_mu);
  if (s_audio_dispose_shutdown || node == NULL) {
    pthread_mutex_unlock(&s_audio_dispose_mu);
    free(node);
    if (is_input) {
      mbt_audio_input_teardown_nogil((mbt_audio_input_t *)inner);
      mbt_audio_input_release((mbt_audio_input_t *)inner);
    } else {
      mbt_audio_stream_teardown_nogil((mbt_audio_stream_t *)inner);
      mbt_audio_stream_release((mbt_audio_stream_t *)inner);
    }
    return;
  }
  if (!s_audio_dispose_started) {
    if (pthread_create(&s_audio_dispose_thread, NULL, mbt_audio_dispose_worker,
                       NULL) == 0) {
      s_audio_dispose_started = 1;
    } else {
      pthread_mutex_unlock(&s_audio_dispose_mu);
      free(node);
      if (is_input) {
        mbt_audio_input_teardown_nogil((mbt_audio_input_t *)inner);
        mbt_audio_input_release((mbt_audio_input_t *)inner);
      } else {
        mbt_audio_stream_teardown_nogil((mbt_audio_stream_t *)inner);
        mbt_audio_stream_release((mbt_audio_stream_t *)inner);
      }
      return;
    }
  }
  node->is_input = is_input;
  node->inner = inner;
  node->next = NULL;
  if (s_audio_dispose_tail != NULL) {
    s_audio_dispose_tail->next = node;
  } else {
    s_audio_dispose_head = node;
  }
  s_audio_dispose_tail = node;
  pthread_cond_signal(&s_audio_dispose_cv);
  pthread_mutex_unlock(&s_audio_dispose_mu);
}

static mbt_audio_stream_t *mbt_audio_stream_retain(void *h) {
  mbt_audio_box_t *box = (mbt_audio_box_t *)h;
  if (box == NULL || box->stream == NULL) {
    return NULL;
  }
  mbt_audio_stream_t *st = box->stream;
  atomic_fetch_add_explicit(&st->refs, 1, memory_order_relaxed);
  return st;
}

static void mbt_audio_stream_release(mbt_audio_stream_t *st) {
  if (st == NULL) {
    return;
  }
  if (atomic_fetch_sub_explicit(&st->refs, 1, memory_order_acq_rel) != 1) {
    return;
  }
  pthread_cond_destroy(&st->cond);
  pthread_mutex_destroy(&st->mu);
  pthread_mutex_destroy(&st->ctrl_mu);
  free(st->ring);
  st->ring = NULL;
  free(st);
}

static void mbt_sleep_ns(uint64_t ns) {
  struct timespec req;
  req.tv_sec = (time_t)(ns / 1000000000ULL);
  req.tv_nsec = (long)(ns % 1000000000ULL);
  while (nanosleep(&req, &req) == -1 && errno == EINTR) {
  }
}

static void *mbt_audio_thread_fn(void *arg) {
  mbt_audio_stream_t *st = (mbt_audio_stream_t *)arg;
  const uint32_t period = st->period_frames;
  const uint32_t ch = (uint32_t)st->channels;
  const size_t chunk_samples = (size_t)period * (size_t)ch;
  float *chunk = (float *)malloc(chunk_samples * sizeof(float));
  if (chunk == NULL) {
    pthread_mutex_lock(&st->mu);
    st->state = MBT_AUDIO_STATE_CLOSED;
    pthread_cond_broadcast(&st->cond);
    pthread_mutex_unlock(&st->mu);
    return NULL;
  }

  for (;;) {
    pthread_mutex_lock(&st->mu);
    while (st->state == MBT_AUDIO_STATE_SUSPENDED) {
      if (st->flush_requested) {
        st->flush_requested = 0;
        void *pa = st->pa_handle;
        void *alsa = st->alsa_handle;
        int32_t be = st->backend;
        pthread_mutex_unlock(&st->mu);
        if (be == MBT_AUDIO_BACKEND_PULSE && pa != NULL) {
          int err = 0;
          s_dl.pa_simple_flush(pa, &err);
        } else if (be == MBT_AUDIO_BACKEND_ALSA && alsa != NULL) {
          s_dl.snd_pcm_drop(alsa);
          s_dl.snd_pcm_prepare(alsa);
        }
        pthread_mutex_lock(&st->mu);
        continue;
      }
      pthread_cond_wait(&st->cond, &st->mu);
    }
    if (st->state == MBT_AUDIO_STATE_CLOSED) {
      pthread_mutex_unlock(&st->mu);
      break;
    }
    if (st->flush_requested) {
      st->flush_requested = 0;
      void *pa = st->pa_handle;
      void *alsa = st->alsa_handle;
      int32_t be = st->backend;
      pthread_mutex_unlock(&st->mu);
      if (be == MBT_AUDIO_BACKEND_PULSE && pa != NULL) {
        int err = 0;
        s_dl.pa_simple_flush(pa, &err);
      } else if (be == MBT_AUDIO_BACKEND_ALSA && alsa != NULL) {
        s_dl.snd_pcm_drop(alsa);
        s_dl.snd_pcm_prepare(alsa);
      }
      continue;
    }

    uint32_t avail = st->buffered_frames;
    uint32_t take = avail < period ? avail : period;
    if (take > 0) {
      uint32_t first = st->cap_frames - st->read_pos;
      if (first > take) {
        first = take;
      }
      memcpy(chunk, st->ring + (size_t)st->read_pos * ch,
             (size_t)first * ch * sizeof(float));
      if (take > first) {
        uint32_t second = take - first;
        memcpy(chunk + (size_t)first * ch, st->ring,
               (size_t)second * ch * sizeof(float));
      }
      st->read_pos = (st->read_pos + take) % st->cap_frames;
      st->buffered_frames -= take;
    }
    if (take < period) {
      memset(chunk + (size_t)take * ch, 0,
             (size_t)(period - take) * ch * sizeof(float));
      if (take == 0) {
        st->underruns += 1;
      }
    }
    int32_t be = st->backend;
    void *pa = st->pa_handle;
    void *alsa = st->alsa_handle;
    uint32_t remaining = st->buffered_frames;
    pthread_mutex_unlock(&st->mu);

    uint64_t lat_us = ((uint64_t)(remaining + period) * 1000000ULL) /
                      (uint64_t)st->sample_rate;
    int wrote_ok = 1;
    if (be == MBT_AUDIO_BACKEND_PULSE && pa != NULL) {
      int err = 0;
      if (s_dl.pa_simple_write(pa, chunk, chunk_samples * sizeof(float),
                               &err) < 0) {
        wrote_ok = 0;
        mbt_sleep_ns(5000000ULL);
      } else if (s_dl.pa_simple_get_latency != NULL) {
        uint64_t pa_lat = s_dl.pa_simple_get_latency(pa, &err);
        if (pa_lat != (uint64_t)-1) {
          lat_us = pa_lat +
                   ((uint64_t)remaining * 1000000ULL) / (uint64_t)st->sample_rate;
        }
      }
    } else if (be == MBT_AUDIO_BACKEND_ALSA && alsa != NULL) {
      long w = s_dl.snd_pcm_writei(alsa, chunk, (unsigned long)period);
#ifdef ESTRPIPE
      if (w == -EPIPE || w == -ESTRPIPE) {
#else
      if (w == -EPIPE) {
#endif
        s_dl.snd_pcm_prepare(alsa);
        w = s_dl.snd_pcm_writei(alsa, chunk, (unsigned long)period);
      }
      if (w < 0) {
        wrote_ok = 0;
        mbt_sleep_ns(5000000ULL);
      }
    } else {
      uint64_t period_ns =
          ((uint64_t)period * 1000000000ULL) / (uint64_t)st->sample_rate;
      if (period_ns > 10000000ULL) {
        period_ns = 10000000ULL;
      }
      mbt_sleep_ns(period_ns);
    }

    if (wrote_ok) {
      pthread_mutex_lock(&st->mu);
      if (st->state == MBT_AUDIO_STATE_RUNNING) {
        st->played_frames += (uint64_t)period;
        st->last_latency_us = lat_us;
      }
      pthread_mutex_unlock(&st->mu);
    }
  }

  free(chunk);
  return NULL;
}

static void mbt_audio_stream_teardown_nogil(mbt_audio_stream_t *st) {
  if (st == NULL) {
    return;
  }
  pthread_mutex_lock(&st->ctrl_mu);
  pthread_mutex_lock(&st->mu);
  st->state = MBT_AUDIO_STATE_CLOSED;
  pthread_cond_broadcast(&st->cond);
  int started = st->thread_started;
  st->thread_started = 0;
  pthread_mutex_unlock(&st->mu);

  if (started) {
    pthread_join(st->thread, NULL);
  }
  if (st->pa_handle != NULL && s_dl.pa_simple_free != NULL) {
    s_dl.pa_simple_free(st->pa_handle);
    st->pa_handle = NULL;
  }
  if (st->alsa_handle != NULL && s_dl.snd_pcm_close != NULL) {
    s_dl.snd_pcm_drop(st->alsa_handle);
    s_dl.snd_pcm_close(st->alsa_handle);
    st->alsa_handle = NULL;
  }
  atomic_store_explicit(&st->torn_down, 1, memory_order_release);
  pthread_mutex_unlock(&st->ctrl_mu);
}

static void mbt_audio_stream_finalize(void *obj) {
  mbt_audio_box_t *box = (mbt_audio_box_t *)obj;
  if (box == NULL || box->stream == NULL) {
    return;
  }
  mbt_audio_stream_t *st = box->stream;
  box->stream = NULL;
  if (atomic_load_explicit(&st->torn_down, memory_order_acquire) != 0) {
    mbt_audio_stream_release(st);
  } else {
    /* Never release GIL or call pthread_join inside a GC finalizer. */
    mbt_audio_dispose_enqueue(0, st);
  }
}

MOONBIT_FFI_EXPORT int32_t mbt_audio_is_null(void *p) { return p == NULL ? 1 : 0; }

MOONBIT_FFI_EXPORT void *mbt_audio_assume_stream(void *p) { return p; }

__attribute__((noinline)) MOONBIT_FFI_EXPORT void mbt_audio_keep_alive_stream(
    void *h) {
  __asm__ __volatile__("" : : "r"(h) : "memory");
}

MOONBIT_FFI_EXPORT int32_t mbt_audio_is_pulse_available(void) {
  mbt_audio_ensure_dl();
  return s_dl.pulse_ready;
}

MOONBIT_FFI_EXPORT int32_t mbt_audio_is_alsa_available(void) {
  mbt_audio_ensure_dl();
  return s_dl.alsa_ready;
}

MOONBIT_FFI_EXPORT moonbit_string_t mbt_audio_take_last_err(void) {
  moonbit_string_t s = linux_utf8_to_string_nonnull(s_last_err, 0);
  s_last_err[0] = '\0';
  return s;
}

MOONBIT_FFI_EXPORT void *mbt_audio_stream_open(
    int32_t sample_rate, int32_t channels, int32_t buffer_frames,
    int32_t prefer_backend, int32_t allow_null_fallback,
    moonbit_string_t app_name, moonbit_string_t stream_name) {
  mbt_audio_set_err(NULL);
  if (sample_rate < 8000 || sample_rate > 384000) {
    mbt_audio_set_err("invalid sample_rate (must be 8000..384000)");
    return NULL;
  }
  if (channels < 1 || channels > 8) {
    mbt_audio_set_err("invalid channels (must be 1..8)");
    return NULL;
  }
  uint32_t cap = buffer_frames > 0 ? (uint32_t)buffer_frames : 4096u;
  if (cap < 256u) {
    cap = 256u;
  }
  if (cap > 1048576u) {
    cap = 1048576u;
  }
  uint32_t period = (uint32_t)(sample_rate / 100); /* ~10ms period */
  if (period < 64u) {
    period = 64u;
  }
  if (period > 512u) {
    period = 512u;
  }
  if (period > cap / 2u) {
    period = cap / 2u;
  }

  mbt_audio_ensure_dl();

  LINUX_STR_TMP(app_u, app_name);
  LINUX_STR_TMP(stream_u, stream_name);
  const char *app_c = (app_u != NULL && app_u[0] != '\0') ? app_u : "mbt-linux";
  const char *stream_c =
      (stream_u != NULL && stream_u[0] != '\0') ? stream_u : "AudioContext";

  int32_t chosen_backend = 0;
  void *pa_handle = NULL;
  void *alsa_handle = NULL;

  {
    LINUX_GIL_RELEASE_SCOPE;
    int try_pulse = (prefer_backend == MBT_AUDIO_BACKEND_AUTO ||
                     prefer_backend == MBT_AUDIO_BACKEND_PULSE);
    int try_alsa = (prefer_backend == MBT_AUDIO_BACKEND_AUTO ||
                    prefer_backend == MBT_AUDIO_BACKEND_ALSA);

    if (try_pulse && s_dl.pulse_ready) {
      mbt_pa_sample_spec_t ss;
      ss.format = MBT_PA_SAMPLE_FLOAT32LE;
      ss.rate = (uint32_t)sample_rate;
      ss.channels = (uint8_t)channels;
      mbt_pa_buffer_attr_t attr;
      uint32_t target_bytes = period * (uint32_t)channels * 4u * 2u;
      attr.maxlength = (uint32_t)-1;
      attr.tlength = target_bytes;
      attr.prebuf = (uint32_t)-1;
      attr.minreq = (uint32_t)-1;
      attr.fragsize = (uint32_t)-1;
      int pa_err = 0;
      pa_handle = s_dl.pa_simple_new(NULL, app_c, MBT_PA_STREAM_PLAYBACK, NULL,
                                     stream_c, &ss, NULL, &attr, &pa_err);
      if (pa_handle != NULL) {
        chosen_backend = MBT_AUDIO_BACKEND_PULSE;
      }
    }

    if (chosen_backend == 0 && try_alsa && s_dl.alsa_ready) {
      void *pcm = NULL;
      if (s_dl.snd_pcm_open(&pcm, "default", 0 /* PLAYBACK */, 0) == 0 &&
          pcm != NULL) {
        if (s_dl.snd_pcm_set_params(pcm, 14 /* FLOAT_LE */,
                                    3 /* RW_INTERLEAVED */,
                                    (unsigned int)channels,
                                    (unsigned int)sample_rate, 1, 50000) == 0) {
          alsa_handle = pcm;
          chosen_backend = MBT_AUDIO_BACKEND_ALSA;
        } else {
          s_dl.snd_pcm_close(pcm);
        }
      }
    }

    if (chosen_backend == 0 &&
        (prefer_backend == MBT_AUDIO_BACKEND_NULL || allow_null_fallback != 0)) {
      chosen_backend = MBT_AUDIO_BACKEND_NULL;
    }
  }

  if (chosen_backend == 0) {
    mbt_audio_set_err(
        "no audio output backend available (PulseAudio/PipeWire/ALSA unreachable and null fallback disabled)");
    return NULL;
  }

  mbt_audio_stream_t *st =
      (mbt_audio_stream_t *)calloc(1, sizeof(mbt_audio_stream_t));
  if (st == NULL) {
    if (pa_handle != NULL) {
      s_dl.pa_simple_free(pa_handle);
    }
    if (alsa_handle != NULL) {
      s_dl.snd_pcm_close(alsa_handle);
    }
    mbt_audio_set_err("out of memory allocating audio stream");
    return NULL;
  }

  st->ring = (float *)calloc((size_t)cap * (size_t)channels, sizeof(float));
  if (st->ring == NULL) {
    if (pa_handle != NULL) {
      s_dl.pa_simple_free(pa_handle);
    }
    if (alsa_handle != NULL) {
      s_dl.snd_pcm_close(alsa_handle);
    }
    free(st);
    mbt_audio_set_err("out of memory allocating audio ring buffer");
    return NULL;
  }

  atomic_init(&st->refs, 1);
  atomic_init(&st->torn_down, 0);
  pthread_mutex_init(&st->ctrl_mu, NULL);
  pthread_mutex_init(&st->mu, NULL);
  pthread_cond_init(&st->cond, NULL);
  st->sample_rate = sample_rate;
  st->channels = channels;
  st->cap_frames = cap;
  st->period_frames = period;
  st->state = MBT_AUDIO_STATE_SUSPENDED;
  st->backend = chosen_backend;
  st->pa_handle = pa_handle;
  st->alsa_handle = alsa_handle;

  if (pthread_create(&st->thread, NULL, mbt_audio_thread_fn, st) != 0) {
    {
      LINUX_GIL_RELEASE_SCOPE;
      mbt_audio_stream_teardown_nogil(st);
    }
    mbt_audio_stream_release(st);
    mbt_audio_set_err("failed to spawn audio playback thread");
    return NULL;
  }
  st->thread_started = 1;

  mbt_audio_box_t *box = (mbt_audio_box_t *)moonbit_make_external_object(
      mbt_audio_stream_finalize, sizeof(mbt_audio_box_t));
  box->stream = st;
  return box;
}

static int32_t mbt_audio_push_frames_impl(mbt_audio_stream_t *st,
                                          const float *samples,
                                          int32_t req_frames) {
  if (st == NULL || samples == NULL || req_frames <= 0) {
    return 0;
  }
  const uint32_t ch = (uint32_t)st->channels;
  pthread_mutex_lock(&st->mu);
  if (st->state == MBT_AUDIO_STATE_CLOSED) {
    pthread_mutex_unlock(&st->mu);
    return -1;
  }
  uint32_t free_frames = st->cap_frames - st->buffered_frames;
  uint32_t take = (uint32_t)req_frames < free_frames ? (uint32_t)req_frames
                                                     : free_frames;
  if (take > 0) {
    uint32_t first = st->cap_frames - st->write_pos;
    if (first > take) {
      first = take;
    }
    memcpy(st->ring + (size_t)st->write_pos * ch, samples,
           (size_t)first * ch * sizeof(float));
    if (take > first) {
      uint32_t second = take - first;
      memcpy(st->ring, samples + (size_t)first * ch,
             (size_t)second * ch * sizeof(float));
    }
    st->write_pos = (st->write_pos + take) % st->cap_frames;
    st->buffered_frames += take;
    st->written_frames += (uint64_t)take;
  }
  pthread_mutex_unlock(&st->mu);
  return (int32_t)take;
}

MOONBIT_FFI_EXPORT int32_t mbt_audio_stream_push_f32(void *h,
                                                     const float *samples,
                                                     int32_t sample_count) {
  mbt_audio_stream_t *st = mbt_audio_stream_retain(h);
  if (st == NULL) {
    return -1;
  }
  if (samples == NULL || sample_count <= 0) {
    int32_t closed = 0;
    pthread_mutex_lock(&st->mu);
    closed = (st->state == MBT_AUDIO_STATE_CLOSED);
    pthread_mutex_unlock(&st->mu);
    mbt_audio_stream_release(st);
    return closed ? -1 : 0;
  }
  int32_t arr_len = Moonbit_array_length(samples);
  if (sample_count > arr_len) {
    sample_count = arr_len;
  }
  int32_t req_frames = sample_count / st->channels;
  int32_t pushed = mbt_audio_push_frames_impl(st, samples, req_frames);
  mbt_audio_stream_release(st);
  return pushed;
}

MOONBIT_FFI_EXPORT int32_t mbt_audio_stream_push_f32_bytes(
    void *h, moonbit_bytes_t pcm_bytes) {
  mbt_audio_stream_t *st = mbt_audio_stream_retain(h);
  if (st == NULL) {
    return -1;
  }
  if (pcm_bytes == NULL) {
    mbt_audio_stream_release(st);
    return 0;
  }
  const void *ptr = linux_bytes_ptr(pcm_bytes);
  size_t len = linux_bytes_len(pcm_bytes);
  size_t frame_bytes = (size_t)st->channels * sizeof(float);
  if (ptr == NULL || frame_bytes == 0 || len < frame_bytes) {
    int32_t closed = 0;
    pthread_mutex_lock(&st->mu);
    closed = (st->state == MBT_AUDIO_STATE_CLOSED);
    pthread_mutex_unlock(&st->mu);
    mbt_audio_stream_release(st);
    return closed ? -1 : 0;
  }
  size_t req_frames = len / frame_bytes;
  if (req_frames > (size_t)INT32_MAX) {
    req_frames = (size_t)INT32_MAX;
  }
  int32_t res = 0;
  if (((uintptr_t)ptr & 3u) == 0u) {
    res = mbt_audio_push_frames_impl(st, (const float *)ptr,
                                     (int32_t)req_frames);
  } else {
    float tmp[512];
    int32_t chunk_cap = 512 / st->channels;
    const uint8_t *src_b = (const uint8_t *)ptr;
    int32_t total_pushed = 0;
    while (total_pushed < (int32_t)req_frames && chunk_cap > 0) {
      int32_t chunk = (int32_t)req_frames - total_pushed;
      if (chunk > chunk_cap) {
        chunk = chunk_cap;
      }
      memcpy(tmp, src_b + (size_t)total_pushed * frame_bytes,
             (size_t)chunk * frame_bytes);
      int32_t w = mbt_audio_push_frames_impl(st, tmp, chunk);
      if (w < 0) {
        res = -1;
        break;
      }
      total_pushed += w;
      res = total_pushed;
      if (w < chunk) {
        break;
      }
    }
  }
  mbt_audio_stream_release(st);
  return res;
}

MOONBIT_FFI_EXPORT int32_t mbt_audio_stream_set_state(void *h,
                                                      int32_t new_state) {
  if (new_state != MBT_AUDIO_STATE_SUSPENDED &&
      new_state != MBT_AUDIO_STATE_RUNNING) {
    return 0;
  }
  mbt_audio_stream_t *st = mbt_audio_stream_retain(h);
  if (st == NULL) {
    return 0;
  }
  pthread_mutex_lock(&st->mu);
  if (st->state == MBT_AUDIO_STATE_CLOSED) {
    pthread_mutex_unlock(&st->mu);
    mbt_audio_stream_release(st);
    return 0;
  }
  if (new_state == MBT_AUDIO_STATE_SUSPENDED &&
      st->state == MBT_AUDIO_STATE_RUNNING) {
    st->flush_requested = 1;
  }
  st->state = new_state;
  pthread_cond_broadcast(&st->cond);
  pthread_mutex_unlock(&st->mu);
  mbt_audio_stream_release(st);
  return 1;
}

MOONBIT_FFI_EXPORT void mbt_audio_stream_clear_buffer(void *h) {
  mbt_audio_stream_t *st = mbt_audio_stream_retain(h);
  if (st == NULL) {
    return;
  }
  pthread_mutex_lock(&st->mu);
  st->read_pos = 0;
  st->write_pos = 0;
  st->buffered_frames = 0;
  st->flush_requested = 1;
  pthread_cond_broadcast(&st->cond);
  pthread_mutex_unlock(&st->mu);
  mbt_audio_stream_release(st);
}

MOONBIT_FFI_EXPORT void mbt_audio_stream_close(void *h) {
  mbt_audio_stream_t *st = mbt_audio_stream_retain(h);
  if (st == NULL) {
    return;
  }
  {
    LINUX_GIL_RELEASE_SCOPE;
    mbt_audio_stream_teardown_nogil(st);
  }
  mbt_audio_stream_release(st);
}

/*
 * Snapshot stream state & clock metrics in 1 FFI call:
 *   out_i32[0] = state (0=Suspended, 1=Running, 2=Closed)
 *   out_i32[1] = backend (1=Pulse, 2=Alsa, 3=Null)
 *   out_i32[2] = buffered_frames
 *   out_i32[3] = cap_frames
 *   out_u64[0] = played_frames
 *   out_u64[1] = written_frames
 *   out_u64[2] = underruns
 *   out_u64[3] = latency_us
 */
MOONBIT_FFI_EXPORT void mbt_audio_stream_stats(void *h, int32_t *out_i32,
                                               uint64_t *out_u64) {
  int has_i32 = (out_i32 != NULL && Moonbit_array_length(out_i32) >= 4);
  int has_u64 = (out_u64 != NULL && Moonbit_array_length(out_u64) >= 4);
  mbt_audio_stream_t *st = mbt_audio_stream_retain(h);
  if (st == NULL) {
    if (has_i32) {
      out_i32[0] = MBT_AUDIO_STATE_CLOSED;
      out_i32[1] = 0;
      out_i32[2] = 0;
      out_i32[3] = 0;
    }
    if (has_u64) {
      out_u64[0] = 0;
      out_u64[1] = 0;
      out_u64[2] = 0;
      out_u64[3] = 0;
    }
    return;
  }
  pthread_mutex_lock(&st->mu);
  if (has_i32) {
    out_i32[0] = st->state;
    out_i32[1] = st->backend;
    out_i32[2] = (int32_t)st->buffered_frames;
    out_i32[3] = (int32_t)st->cap_frames;
  }
  if (has_u64) {
    out_u64[0] = st->played_frames;
    out_u64[1] = st->written_frames;
    out_u64[2] = st->underruns;
    out_u64[3] = st->last_latency_us;
  }
  pthread_mutex_unlock(&st->mu);
  mbt_audio_stream_release(st);
}

/* ============================================================================
 * AudioInputStream: Lazy dlopen PulseAudio / ALSA / NullSink capture stream
 * ============================================================================ */

struct mbt_audio_input {
  _Atomic int32_t refs;
  _Atomic int32_t torn_down;
  pthread_mutex_t ctrl_mu;
  pthread_mutex_t mu;
  pthread_cond_t cond;
  pthread_t thread;
  int thread_started;

  int32_t sample_rate;
  int32_t channels;
  uint32_t cap_frames;
  uint32_t period_frames;

  float *ring;
  uint32_t read_pos;
  uint32_t write_pos;
  uint32_t buffered_frames;

  int32_t state;
  int32_t backend;
  int32_t flush_requested;

  void *pa_handle;
  void *alsa_handle;

  uint64_t captured_frames;
  uint64_t overruns;
};

typedef struct {
  mbt_audio_input_t *stream;
} mbt_audio_input_box_t;

static mbt_audio_input_t *mbt_audio_input_retain(void *h) {
  mbt_audio_input_box_t *box = (mbt_audio_input_box_t *)h;
  if (box == NULL || box->stream == NULL) {
    return NULL;
  }
  mbt_audio_input_t *st = box->stream;
  atomic_fetch_add_explicit(&st->refs, 1, memory_order_relaxed);
  return st;
}

static void mbt_audio_input_release(mbt_audio_input_t *st) {
  if (st == NULL) {
    return;
  }
  if (atomic_fetch_sub_explicit(&st->refs, 1, memory_order_acq_rel) != 1) {
    return;
  }
  pthread_cond_destroy(&st->cond);
  pthread_mutex_destroy(&st->mu);
  pthread_mutex_destroy(&st->ctrl_mu);
  free(st->ring);
  st->ring = NULL;
  free(st);
}

static void mbt_audio_input_ring_push_locked(mbt_audio_input_t *st,
                                             const float *samples,
                                             uint32_t frames) {
  if (frames == 0) {
    return;
  }
  const uint32_t ch = (uint32_t)st->channels;
  if (frames >= st->cap_frames) {
    uint32_t skip = frames - st->cap_frames;
    st->overruns += (uint64_t)(st->buffered_frames + skip);
    memcpy(st->ring, samples + (size_t)skip * ch,
           (size_t)st->cap_frames * ch * sizeof(float));
    st->read_pos = 0;
    st->write_pos = 0;
    st->buffered_frames = st->cap_frames;
    st->captured_frames += (uint64_t)frames;
    return;
  }
  uint32_t free_frames = st->cap_frames - st->buffered_frames;
  if (frames > free_frames) {
    uint32_t drop = frames - free_frames;
    st->read_pos = (st->read_pos + drop) % st->cap_frames;
    st->buffered_frames -= drop;
    st->overruns += (uint64_t)drop;
  }
  uint32_t first = st->cap_frames - st->write_pos;
  if (first > frames) {
    first = frames;
  }
  memcpy(st->ring + (size_t)st->write_pos * ch, samples,
         (size_t)first * ch * sizeof(float));
  if (frames > first) {
    uint32_t second = frames - first;
    memcpy(st->ring, samples + (size_t)first * ch,
           (size_t)second * ch * sizeof(float));
  }
  st->write_pos = (st->write_pos + frames) % st->cap_frames;
  st->buffered_frames += frames;
  st->captured_frames += (uint64_t)frames;
}

static void *mbt_audio_input_thread_fn(void *arg) {
  mbt_audio_input_t *st = (mbt_audio_input_t *)arg;
  const uint32_t period = st->period_frames;
  const uint32_t ch = (uint32_t)st->channels;
  const size_t chunk_samples = (size_t)period * (size_t)ch;
  float *chunk = (float *)malloc(chunk_samples * sizeof(float));
  if (chunk == NULL) {
    pthread_mutex_lock(&st->mu);
    st->state = MBT_AUDIO_STATE_CLOSED;
    pthread_cond_broadcast(&st->cond);
    pthread_mutex_unlock(&st->mu);
    return NULL;
  }

  for (;;) {
    pthread_mutex_lock(&st->mu);
    while (st->state == MBT_AUDIO_STATE_SUSPENDED) {
      if (st->flush_requested) {
        st->flush_requested = 0;
        void *pa = st->pa_handle;
        void *alsa = st->alsa_handle;
        int32_t be = st->backend;
        pthread_mutex_unlock(&st->mu);
        if (be == MBT_AUDIO_BACKEND_PULSE && pa != NULL) {
          int err = 0;
          s_dl.pa_simple_flush(pa, &err);
        } else if (be == MBT_AUDIO_BACKEND_ALSA && alsa != NULL) {
          s_dl.snd_pcm_drop(alsa);
          s_dl.snd_pcm_prepare(alsa);
        }
        pthread_mutex_lock(&st->mu);
        continue;
      }
      pthread_cond_wait(&st->cond, &st->mu);
    }
    if (st->state == MBT_AUDIO_STATE_CLOSED) {
      pthread_mutex_unlock(&st->mu);
      break;
    }
    if (st->flush_requested) {
      st->flush_requested = 0;
      void *pa = st->pa_handle;
      void *alsa = st->alsa_handle;
      int32_t be = st->backend;
      pthread_mutex_unlock(&st->mu);
      if (be == MBT_AUDIO_BACKEND_PULSE && pa != NULL) {
        int err = 0;
        s_dl.pa_simple_flush(pa, &err);
      } else if (be == MBT_AUDIO_BACKEND_ALSA && alsa != NULL) {
        s_dl.snd_pcm_drop(alsa);
        s_dl.snd_pcm_prepare(alsa);
      }
      continue;
    }
    int32_t be = st->backend;
    void *pa = st->pa_handle;
    void *alsa = st->alsa_handle;
    pthread_mutex_unlock(&st->mu);

    uint32_t got_frames = 0;
    if (be == MBT_AUDIO_BACKEND_PULSE && pa != NULL &&
        s_dl.pa_simple_read != NULL) {
      int err = 0;
      if (s_dl.pa_simple_read(pa, chunk, chunk_samples * sizeof(float), &err) ==
          0) {
        got_frames = period;
      } else {
        mbt_sleep_ns(5000000ULL);
      }
    } else if (be == MBT_AUDIO_BACKEND_ALSA && alsa != NULL &&
               s_dl.snd_pcm_readi != NULL) {
      long r = s_dl.snd_pcm_readi(alsa, chunk, (unsigned long)period);
      if (r == -EPIPE) {
        s_dl.snd_pcm_prepare(alsa);
        r = s_dl.snd_pcm_readi(alsa, chunk, (unsigned long)period);
      }
      if (r > 0) {
        got_frames = (uint32_t)r;
      } else {
        mbt_sleep_ns(5000000ULL);
      }
    } else {
      /* NullSink capture: sleep passively; samples come from inject_test_samples */
      uint64_t period_ns =
          ((uint64_t)period * 1000000000ULL) / (uint64_t)st->sample_rate;
      if (period_ns > 10000000ULL) {
        period_ns = 10000000ULL;
      }
      mbt_sleep_ns(period_ns);
    }

    if (got_frames > 0) {
      pthread_mutex_lock(&st->mu);
      if (st->state == MBT_AUDIO_STATE_RUNNING) {
        mbt_audio_input_ring_push_locked(st, chunk, got_frames);
      }
      pthread_mutex_unlock(&st->mu);
    }
  }

  free(chunk);
  return NULL;
}

static void mbt_audio_input_teardown_nogil(mbt_audio_input_t *st) {
  if (st == NULL) {
    return;
  }
  pthread_mutex_lock(&st->ctrl_mu);
  pthread_mutex_lock(&st->mu);
  st->state = MBT_AUDIO_STATE_CLOSED;
  pthread_cond_broadcast(&st->cond);
  int started = st->thread_started;
  st->thread_started = 0;
  pthread_mutex_unlock(&st->mu);

  if (started) {
    pthread_join(st->thread, NULL);
  }
  if (st->pa_handle != NULL && s_dl.pa_simple_free != NULL) {
    s_dl.pa_simple_free(st->pa_handle);
    st->pa_handle = NULL;
  }
  if (st->alsa_handle != NULL && s_dl.snd_pcm_close != NULL) {
    s_dl.snd_pcm_drop(st->alsa_handle);
    s_dl.snd_pcm_close(st->alsa_handle);
    st->alsa_handle = NULL;
  }
  atomic_store_explicit(&st->torn_down, 1, memory_order_release);
  pthread_mutex_unlock(&st->ctrl_mu);
}

static void mbt_audio_input_finalize(void *obj) {
  mbt_audio_input_box_t *box = (mbt_audio_input_box_t *)obj;
  if (box == NULL || box->stream == NULL) {
    return;
  }
  mbt_audio_input_t *st = box->stream;
  box->stream = NULL;
  if (atomic_load_explicit(&st->torn_down, memory_order_acquire) != 0) {
    mbt_audio_input_release(st);
  } else {
    /* Never release GIL or call pthread_join inside a GC finalizer. */
    mbt_audio_dispose_enqueue(1, st);
  }
}

MOONBIT_FFI_EXPORT void *mbt_audio_input_assume_stream(void *p) { return p; }

__attribute__((noinline)) MOONBIT_FFI_EXPORT void mbt_audio_input_keep_alive(
    void *h) {
  __asm__ __volatile__("" : : "r"(h) : "memory");
}

MOONBIT_FFI_EXPORT void *mbt_audio_input_open(
    int32_t sample_rate, int32_t channels, int32_t buffer_frames,
    int32_t prefer_backend, int32_t allow_null_fallback,
    moonbit_string_t app_name, moonbit_string_t stream_name) {
  mbt_audio_set_err(NULL);
  if (sample_rate < 8000 || sample_rate > 384000) {
    mbt_audio_set_err("invalid sample_rate (must be 8000..384000)");
    return NULL;
  }
  if (channels < 1 || channels > 8) {
    mbt_audio_set_err("invalid channels (must be 1..8)");
    return NULL;
  }
  uint32_t cap = buffer_frames > 0 ? (uint32_t)buffer_frames : 4096u;
  if (cap < 256u) {
    cap = 256u;
  }
  if (cap > 1048576u) {
    cap = 1048576u;
  }
  uint32_t period = (uint32_t)(sample_rate / 100);
  if (period < 64u) {
    period = 64u;
  }
  if (period > 512u) {
    period = 512u;
  }
  if (period > cap / 2u) {
    period = cap / 2u;
  }

  mbt_audio_ensure_dl();

  LINUX_STR_TMP(app_u, app_name);
  LINUX_STR_TMP(stream_u, stream_name);
  const char *app_c = (app_u != NULL && app_u[0] != '\0') ? app_u : "mbt-linux";
  const char *stream_c =
      (stream_u != NULL && stream_u[0] != '\0') ? stream_u : "AudioInput";

  int32_t chosen_backend = 0;
  void *pa_handle = NULL;
  void *alsa_handle = NULL;

  {
    LINUX_GIL_RELEASE_SCOPE;
    int try_pulse = (prefer_backend == MBT_AUDIO_BACKEND_AUTO ||
                     prefer_backend == MBT_AUDIO_BACKEND_PULSE);
    int try_alsa = (prefer_backend == MBT_AUDIO_BACKEND_AUTO ||
                    prefer_backend == MBT_AUDIO_BACKEND_ALSA);

    if (try_pulse && s_dl.pulse_ready && s_dl.pa_simple_read != NULL) {
      mbt_pa_sample_spec_t ss;
      ss.format = MBT_PA_SAMPLE_FLOAT32LE;
      ss.rate = (uint32_t)sample_rate;
      ss.channels = (uint8_t)channels;
      mbt_pa_buffer_attr_t attr;
      uint32_t frag_bytes = period * (uint32_t)channels * 4u;
      attr.maxlength = (uint32_t)-1;
      attr.tlength = (uint32_t)-1;
      attr.prebuf = (uint32_t)-1;
      attr.minreq = (uint32_t)-1;
      attr.fragsize = frag_bytes;
      int pa_err = 0;
      pa_handle = s_dl.pa_simple_new(NULL, app_c, MBT_PA_STREAM_RECORD, NULL,
                                     stream_c, &ss, NULL, &attr, &pa_err);
      if (pa_handle != NULL) {
        chosen_backend = MBT_AUDIO_BACKEND_PULSE;
      }
    }

    if (chosen_backend == 0 && try_alsa && s_dl.alsa_ready &&
        s_dl.snd_pcm_readi != NULL) {
      void *pcm = NULL;
      if (s_dl.snd_pcm_open(&pcm, "default", MBT_SND_PCM_STREAM_CAPTURE, 0) ==
              0 &&
          pcm != NULL) {
        if (s_dl.snd_pcm_set_params(pcm, 14 /* FLOAT_LE */,
                                    3 /* RW_INTERLEAVED */,
                                    (unsigned int)channels,
                                    (unsigned int)sample_rate, 1, 50000) == 0) {
          alsa_handle = pcm;
          chosen_backend = MBT_AUDIO_BACKEND_ALSA;
        } else {
          s_dl.snd_pcm_close(pcm);
        }
      }
    }

    if (chosen_backend == 0 &&
        (prefer_backend == MBT_AUDIO_BACKEND_NULL || allow_null_fallback != 0)) {
      chosen_backend = MBT_AUDIO_BACKEND_NULL;
    }
  }

  if (chosen_backend == 0) {
    mbt_audio_set_err(
        "no audio input backend available (PulseAudio/PipeWire/ALSA unreachable and null fallback disabled)");
    return NULL;
  }

  mbt_audio_input_t *st =
      (mbt_audio_input_t *)calloc(1, sizeof(mbt_audio_input_t));
  if (st == NULL) {
    if (pa_handle != NULL) {
      s_dl.pa_simple_free(pa_handle);
    }
    if (alsa_handle != NULL) {
      s_dl.snd_pcm_close(alsa_handle);
    }
    mbt_audio_set_err("out of memory allocating audio input stream");
    return NULL;
  }

  st->ring = (float *)calloc((size_t)cap * (size_t)channels, sizeof(float));
  if (st->ring == NULL) {
    if (pa_handle != NULL) {
      s_dl.pa_simple_free(pa_handle);
    }
    if (alsa_handle != NULL) {
      s_dl.snd_pcm_close(alsa_handle);
    }
    free(st);
    mbt_audio_set_err("out of memory allocating audio input ring buffer");
    return NULL;
  }

  atomic_init(&st->refs, 1);
  atomic_init(&st->torn_down, 0);
  pthread_mutex_init(&st->ctrl_mu, NULL);
  pthread_mutex_init(&st->mu, NULL);
  pthread_cond_init(&st->cond, NULL);
  st->sample_rate = sample_rate;
  st->channels = channels;
  st->cap_frames = cap;
  st->period_frames = period;
  st->state = MBT_AUDIO_STATE_SUSPENDED;
  st->backend = chosen_backend;
  st->pa_handle = pa_handle;
  st->alsa_handle = alsa_handle;

  if (pthread_create(&st->thread, NULL, mbt_audio_input_thread_fn, st) != 0) {
    {
      LINUX_GIL_RELEASE_SCOPE;
      mbt_audio_input_teardown_nogil(st);
    }
    mbt_audio_input_release(st);
    mbt_audio_set_err("failed to spawn audio capture thread");
    return NULL;
  }
  st->thread_started = 1;

  mbt_audio_input_box_t *box =
      (mbt_audio_input_box_t *)moonbit_make_external_object(
          mbt_audio_input_finalize, sizeof(mbt_audio_input_box_t));
  box->stream = st;
  return box;
}

MOONBIT_FFI_EXPORT int32_t mbt_audio_input_pull_f32(void *h, float *out_samples,
                                                    int32_t max_sample_count) {
  mbt_audio_input_t *st = mbt_audio_input_retain(h);
  if (st == NULL) {
    return -1;
  }
  if (out_samples == NULL || max_sample_count <= 0) {
    int32_t closed = 0;
    pthread_mutex_lock(&st->mu);
    closed = (st->state == MBT_AUDIO_STATE_CLOSED);
    pthread_mutex_unlock(&st->mu);
    mbt_audio_input_release(st);
    return closed ? -1 : 0;
  }
  int32_t arr_len = Moonbit_array_length(out_samples);
  if (max_sample_count > arr_len) {
    max_sample_count = arr_len;
  }
  const uint32_t ch = (uint32_t)st->channels;
  uint32_t req_frames = (uint32_t)(max_sample_count / st->channels);
  if (req_frames == 0) {
    int32_t closed = 0;
    pthread_mutex_lock(&st->mu);
    closed = (st->state == MBT_AUDIO_STATE_CLOSED);
    pthread_mutex_unlock(&st->mu);
    mbt_audio_input_release(st);
    return closed ? -1 : 0;
  }

  pthread_mutex_lock(&st->mu);
  if (st->state == MBT_AUDIO_STATE_CLOSED) {
    pthread_mutex_unlock(&st->mu);
    mbt_audio_input_release(st);
    return -1;
  }
  uint32_t avail = st->buffered_frames;
  uint32_t take = req_frames < avail ? req_frames : avail;
  if (take > 0) {
    uint32_t first = st->cap_frames - st->read_pos;
    if (first > take) {
      first = take;
    }
    memcpy(out_samples, st->ring + (size_t)st->read_pos * ch,
           (size_t)first * ch * sizeof(float));
    if (take > first) {
      uint32_t second = take - first;
      memcpy(out_samples + (size_t)first * ch, st->ring,
             (size_t)second * ch * sizeof(float));
    }
    st->read_pos = (st->read_pos + take) % st->cap_frames;
    st->buffered_frames -= take;
  }
  pthread_mutex_unlock(&st->mu);
  mbt_audio_input_release(st);
  return (int32_t)take;
}

MOONBIT_FFI_EXPORT int32_t mbt_audio_input_inject_f32(void *h,
                                                      const float *samples,
                                                      int32_t sample_count) {
  mbt_audio_input_t *st = mbt_audio_input_retain(h);
  if (st == NULL) {
    return -1;
  }
  if (samples == NULL || sample_count <= 0) {
    int32_t closed = 0;
    pthread_mutex_lock(&st->mu);
    closed = (st->state == MBT_AUDIO_STATE_CLOSED);
    pthread_mutex_unlock(&st->mu);
    mbt_audio_input_release(st);
    return closed ? -1 : 0;
  }
  int32_t arr_len = Moonbit_array_length(samples);
  if (sample_count > arr_len) {
    sample_count = arr_len;
  }
  uint32_t frames = (uint32_t)(sample_count / st->channels);
  if (frames == 0) {
    int32_t closed = 0;
    pthread_mutex_lock(&st->mu);
    closed = (st->state == MBT_AUDIO_STATE_CLOSED);
    pthread_mutex_unlock(&st->mu);
    mbt_audio_input_release(st);
    return closed ? -1 : 0;
  }
  pthread_mutex_lock(&st->mu);
  if (st->state == MBT_AUDIO_STATE_CLOSED) {
    pthread_mutex_unlock(&st->mu);
    mbt_audio_input_release(st);
    return -1;
  }
  mbt_audio_input_ring_push_locked(st, samples, frames);
  pthread_mutex_unlock(&st->mu);
  mbt_audio_input_release(st);
  return (int32_t)frames;
}

MOONBIT_FFI_EXPORT int32_t mbt_audio_input_set_state(void *h,
                                                     int32_t new_state) {
  if (new_state != MBT_AUDIO_STATE_SUSPENDED &&
      new_state != MBT_AUDIO_STATE_RUNNING) {
    return 0;
  }
  mbt_audio_input_t *st = mbt_audio_input_retain(h);
  if (st == NULL) {
    return 0;
  }
  pthread_mutex_lock(&st->mu);
  if (st->state == MBT_AUDIO_STATE_CLOSED) {
    pthread_mutex_unlock(&st->mu);
    mbt_audio_input_release(st);
    return 0;
  }
  if (new_state == MBT_AUDIO_STATE_SUSPENDED &&
      st->state == MBT_AUDIO_STATE_RUNNING) {
    st->flush_requested = 1;
  }
  st->state = new_state;
  pthread_cond_broadcast(&st->cond);
  pthread_mutex_unlock(&st->mu);
  mbt_audio_input_release(st);
  return 1;
}

MOONBIT_FFI_EXPORT void mbt_audio_input_clear_buffer(void *h) {
  mbt_audio_input_t *st = mbt_audio_input_retain(h);
  if (st == NULL) {
    return;
  }
  pthread_mutex_lock(&st->mu);
  st->read_pos = 0;
  st->write_pos = 0;
  st->buffered_frames = 0;
  st->flush_requested = 1;
  pthread_cond_broadcast(&st->cond);
  pthread_mutex_unlock(&st->mu);
  mbt_audio_input_release(st);
}

MOONBIT_FFI_EXPORT void mbt_audio_input_close(void *h) {
  mbt_audio_input_t *st = mbt_audio_input_retain(h);
  if (st == NULL) {
    return;
  }
  {
    LINUX_GIL_RELEASE_SCOPE;
    mbt_audio_input_teardown_nogil(st);
  }
  mbt_audio_input_release(st);
}

MOONBIT_FFI_EXPORT void mbt_audio_input_stats(void *h, int32_t *out_i32,
                                              uint64_t *out_u64) {
  int has_i32 = (out_i32 != NULL && Moonbit_array_length(out_i32) >= 4);
  int has_u64 = (out_u64 != NULL && Moonbit_array_length(out_u64) >= 2);
  mbt_audio_input_t *st = mbt_audio_input_retain(h);
  if (st == NULL) {
    if (has_i32) {
      out_i32[0] = MBT_AUDIO_STATE_CLOSED;
      out_i32[1] = 0;
      out_i32[2] = 0;
      out_i32[3] = 0;
    }
    if (has_u64) {
      out_u64[0] = 0;
      out_u64[1] = 0;
    }
    return;
  }
  pthread_mutex_lock(&st->mu);
  if (has_i32) {
    out_i32[0] = st->state;
    out_i32[1] = st->backend;
    out_i32[2] = (int32_t)st->buffered_frames;
    out_i32[3] = (int32_t)st->cap_frames;
  }
  if (has_u64) {
    out_u64[0] = st->captured_frames;
    out_u64[1] = st->overruns;
  }
  pthread_mutex_unlock(&st->mu);
  mbt_audio_input_release(st);
}

/* ============================================================================
 * Audio Decoding: Built-in RIFF/WAVE + lazy dlopen GStreamer 1.0 (Linux)
 * ============================================================================ */

static uint16_t mbt_rd_u16le(const uint8_t *p) {
  return (uint16_t)((uint16_t)p[0] | ((uint16_t)p[1] << 8));
}

static uint32_t mbt_rd_u32le(const uint8_t *p) {
  return (uint32_t)p[0] | ((uint32_t)p[1] << 8) | ((uint32_t)p[2] << 16) |
         ((uint32_t)p[3] << 24);
}

static int mbt_try_decode_wav(const uint8_t *buf, size_t len,
                              float **out_samples, int32_t *out_rate,
                              int32_t *out_channels, int32_t *out_frames) {
  if (len < 12 || memcmp(buf, "RIFF", 4) != 0 ||
      memcmp(buf + 8, "WAVE", 4) != 0) {
    return 0; /* not a WAV container */
  }
  int have_fmt = 0;
  uint16_t fmt_tag = 0;
  uint16_t channels = 0;
  uint32_t sample_rate = 0;
  uint16_t bits_per_sample = 0;
  const uint8_t *data_ptr = NULL;
  size_t data_len = 0;

  size_t pos = 12;
  while (pos <= len && len - pos >= 8u) {
    const uint8_t *cid = buf + pos;
    uint32_t csz = mbt_rd_u32le(buf + pos + 4);
    pos += 8;
    if ((size_t)csz > len - pos) {
      csz = (uint32_t)(len - pos);
    }
    if (memcmp(cid, "fmt ", 4) == 0 && csz >= 16) {
      fmt_tag = mbt_rd_u16le(buf + pos);
      channels = mbt_rd_u16le(buf + pos + 2);
      sample_rate = mbt_rd_u32le(buf + pos + 4);
      bits_per_sample = mbt_rd_u16le(buf + pos + 14);
      if (fmt_tag == 0xFFFE && csz >= 40) {
        fmt_tag = mbt_rd_u16le(buf + pos + 24);
      }
      have_fmt = 1;
    } else if (memcmp(cid, "data", 4) == 0) {
      data_ptr = buf + pos;
      data_len = csz;
    }
    size_t step = (size_t)csz + (size_t)(csz & 1u);
    if (step > len - pos) {
      break;
    }
    pos += step;
  }

  if (!have_fmt || data_ptr == NULL || channels < 1 || channels > 32 ||
      sample_rate < 1000 || sample_rate > 384000) {
    mbt_audio_set_err("invalid or truncated WAV header");
    return -1;
  }
  uint32_t bytes_per_sample = bits_per_sample / 8u;
  if (bytes_per_sample == 0 ||
      (fmt_tag != 1 && fmt_tag != 3) ||
      (fmt_tag == 1 && bits_per_sample != 8 && bits_per_sample != 16 &&
       bits_per_sample != 24 && bits_per_sample != 32) ||
      (fmt_tag == 3 && bits_per_sample != 32 && bits_per_sample != 64)) {
    mbt_audio_set_err("unsupported WAV sample format");
    return -1;
  }

  size_t frame_bytes = (size_t)channels * (size_t)bytes_per_sample;
  size_t frames = data_len / frame_bytes;
  if (frames == 0 || frames > (size_t)INT32_MAX / (size_t)channels) {
    mbt_audio_set_err("WAV contains zero or too many frames");
    return -1;
  }

  size_t total_samples = frames * (size_t)channels;
  float *dst = moonbit_make_float_array_raw((int32_t)total_samples);
  if (fmt_tag == 1 && bits_per_sample == 8) {
    for (size_t i = 0; i < total_samples; i++) {
      dst[i] = ((float)data_ptr[i] - 128.0f) / 128.0f;
    }
  } else if (fmt_tag == 1 && bits_per_sample == 16) {
    for (size_t i = 0; i < total_samples; i++) {
      int16_t v = (int16_t)mbt_rd_u16le(data_ptr + i * 2);
      dst[i] = (float)v / 32768.0f;
    }
  } else if (fmt_tag == 1 && bits_per_sample == 24) {
    for (size_t i = 0; i < total_samples; i++) {
      const uint8_t *p = data_ptr + i * 3;
      int32_t v = (int32_t)((uint32_t)p[0] | ((uint32_t)p[1] << 8) |
                            ((uint32_t)p[2] << 16));
      if (v & 0x800000) {
        v |= ~0xFFFFFF;
      }
      dst[i] = (float)v / 8388608.0f;
    }
  } else if (fmt_tag == 1 && bits_per_sample == 32) {
    for (size_t i = 0; i < total_samples; i++) {
      int32_t v = (int32_t)mbt_rd_u32le(data_ptr + i * 4);
      dst[i] = (float)((double)v / 2147483648.0);
    }
  } else if (fmt_tag == 3 && bits_per_sample == 32) {
    for (size_t i = 0; i < total_samples; i++) {
      uint32_t u = mbt_rd_u32le(data_ptr + i * 4);
      float f = 0.0f;
      memcpy(&f, &u, sizeof(float));
      dst[i] = f;
    }
  } else {
    for (size_t i = 0; i < total_samples; i++) {
      uint64_t lo = mbt_rd_u32le(data_ptr + i * 8);
      uint64_t hi = mbt_rd_u32le(data_ptr + i * 8 + 4);
      uint64_t u = lo | (hi << 32);
      double d = 0.0;
      memcpy(&d, &u, sizeof(double));
      dst[i] = (float)d;
    }
  }

  *out_samples = dst;
  *out_rate = (int32_t)sample_rate;
  *out_channels = (int32_t)channels;
  *out_frames = (int32_t)frames;
  return 1;
}

typedef struct {
  int ready;
  void *gst_lib;
  void *app_lib;
  int (*gst_init_check)(int *argc, char ***argv, void **err);
  void *(*gst_parse_launch)(const char *desc, void **err);
  void *(*gst_bin_get_by_name)(void *bin, const char *name);
  void *(*gst_buffer_new_allocate)(void *allocator, size_t size, void *params);
  size_t (*gst_buffer_fill)(void *buffer, size_t offset, const void *src,
                            size_t size);
  size_t (*gst_buffer_get_size)(void *buffer);
  size_t (*gst_buffer_extract)(void *buffer, size_t offset, void *dest,
                               size_t size);
  int (*gst_element_set_state)(void *element, int state);
  void (*gst_object_unref)(void *obj);
  void (*gst_mini_object_unref)(void *mini_obj);
  void *(*gst_sample_get_caps)(void *sample);
  void *(*gst_sample_get_buffer)(void *sample);
  void *(*gst_caps_get_structure)(void *caps, unsigned int idx);
  int (*gst_structure_get_int)(void *st, const char *field, int *val);
  int (*gst_app_src_push_buffer)(void *appsrc, void *buffer);
  int (*gst_app_src_end_of_stream)(void *appsrc);
  void *(*gst_app_sink_pull_sample)(void *appsink);
  void *(*gst_app_sink_try_pull_sample)(void *appsink, uint64_t timeout);
  int (*gst_app_sink_is_eos)(void *appsink);
  void *(*gst_element_get_bus)(void *element);
  void *(*gst_bus_pop_filtered)(void *bus, uint32_t types);
  void (*g_error_free)(void *err);
} mbt_gst_dl_t;

static mbt_gst_dl_t s_gst;
static pthread_once_t s_gst_once = PTHREAD_ONCE_INIT;

static void mbt_gst_init_once(void) {
#ifdef __linux__
  static const char *const gst_names[] = {
      "libgstreamer-1.0.so.0",
      "libgstreamer-1.0.so",
      "/usr/lib/aarch64-linux-gnu/libgstreamer-1.0.so.0",
      "/usr/lib/x86_64-linux-gnu/libgstreamer-1.0.so.0",
  };
  static const char *const app_names[] = {
      "libgstapp-1.0.so.0",
      "libgstapp-1.0.so",
      "/usr/lib/aarch64-linux-gnu/libgstapp-1.0.so.0",
      "/usr/lib/x86_64-linux-gnu/libgstapp-1.0.so.0",
  };
  void *glib = mbt_dlopen_any(gst_names, sizeof(gst_names) / sizeof(gst_names[0]));
  void *alib = mbt_dlopen_any(app_names, sizeof(app_names) / sizeof(app_names[0]));
  if (glib == NULL || alib == NULL) {
    return;
  }
  s_gst.gst_lib = glib;
  s_gst.app_lib = alib;
  s_gst.gst_init_check = dlsym(glib, "gst_init_check");
  s_gst.gst_parse_launch = dlsym(glib, "gst_parse_launch");
  s_gst.gst_bin_get_by_name = dlsym(glib, "gst_bin_get_by_name");
  s_gst.gst_buffer_new_allocate = dlsym(glib, "gst_buffer_new_allocate");
  s_gst.gst_buffer_fill = dlsym(glib, "gst_buffer_fill");
  s_gst.gst_buffer_get_size = dlsym(glib, "gst_buffer_get_size");
  s_gst.gst_buffer_extract = dlsym(glib, "gst_buffer_extract");
  s_gst.gst_element_set_state = dlsym(glib, "gst_element_set_state");
  s_gst.gst_object_unref = dlsym(glib, "gst_object_unref");
  s_gst.gst_mini_object_unref = dlsym(glib, "gst_mini_object_unref");
  s_gst.gst_sample_get_caps = dlsym(glib, "gst_sample_get_caps");
  s_gst.gst_sample_get_buffer = dlsym(glib, "gst_sample_get_buffer");
  s_gst.gst_caps_get_structure = dlsym(glib, "gst_caps_get_structure");
  s_gst.gst_structure_get_int = dlsym(glib, "gst_structure_get_int");
  s_gst.gst_app_src_push_buffer = dlsym(alib, "gst_app_src_push_buffer");
  s_gst.gst_app_src_end_of_stream = dlsym(alib, "gst_app_src_end_of_stream");
  s_gst.gst_app_sink_pull_sample = dlsym(alib, "gst_app_sink_pull_sample");
  s_gst.gst_app_sink_try_pull_sample = dlsym(alib, "gst_app_sink_try_pull_sample");
  s_gst.gst_app_sink_is_eos = dlsym(alib, "gst_app_sink_is_eos");
  s_gst.gst_element_get_bus = dlsym(glib, "gst_element_get_bus");
  s_gst.gst_bus_pop_filtered = dlsym(glib, "gst_bus_pop_filtered");
  s_gst.g_error_free = dlsym(glib, "g_error_free");
  if (s_gst.g_error_free == NULL) {
    s_gst.g_error_free = dlsym(RTLD_DEFAULT, "g_error_free");
  }
  if (s_gst.gst_init_check && s_gst.gst_parse_launch &&
      s_gst.gst_bin_get_by_name && s_gst.gst_buffer_new_allocate &&
      s_gst.gst_buffer_fill && s_gst.gst_buffer_get_size &&
      s_gst.gst_buffer_extract && s_gst.gst_element_set_state &&
      s_gst.gst_object_unref && s_gst.gst_mini_object_unref &&
      s_gst.gst_sample_get_caps && s_gst.gst_sample_get_buffer &&
      s_gst.gst_caps_get_structure && s_gst.gst_structure_get_int &&
      s_gst.gst_app_src_push_buffer && s_gst.gst_app_src_end_of_stream &&
      (s_gst.gst_app_sink_try_pull_sample || s_gst.gst_app_sink_pull_sample)) {
    void *err = NULL;
    if (s_gst.gst_init_check(NULL, NULL, &err)) {
      s_gst.ready = 1;
    }
    if (err != NULL && s_gst.g_error_free != NULL) {
      s_gst.g_error_free(err);
    }
  }
#endif
}

static void mbt_gst_ensure_dl(void) {
  pthread_once(&s_gst_once, mbt_gst_init_once);
}

MOONBIT_FFI_EXPORT int32_t mbt_audio_is_gstreamer_available(void) {
  mbt_gst_ensure_dl();
  return s_gst.ready;
}

MOONBIT_FFI_EXPORT float *mbt_audio_decode_bytes(moonbit_bytes_t data,
                                                 int32_t offset, int32_t len,
                                                 int32_t *out_meta) {
  mbt_audio_set_err(NULL);
  int has_meta = (out_meta != NULL && Moonbit_array_length(out_meta) >= 4);
  if (has_meta) {
    out_meta[0] = 0;
    out_meta[1] = 0;
    out_meta[2] = 0;
    out_meta[3] = 0;
  }
  if (data == NULL || offset < 0 || len <= 0) {
    mbt_audio_set_err("empty audio data");
    return moonbit_make_float_array_raw(0);
  }
  size_t total_len = linux_bytes_len(data);
  if ((size_t)offset > total_len || (size_t)len > total_len - (size_t)offset) {
    mbt_audio_set_err("audio byte slice out of bounds");
    return moonbit_make_float_array_raw(0);
  }
  const uint8_t *ptr = (const uint8_t *)linux_bytes_ptr(data) + (size_t)offset;

  /* Fast-path: built-in RIFF/WAVE decoder (all hosts) */
  float *wav_samples = NULL;
  int32_t rate = 0, ch = 0, frames = 0;
  int wav_rc =
      mbt_try_decode_wav(ptr, (size_t)len, &wav_samples, &rate, &ch, &frames);
  if (wav_rc == 1) {
    if (has_meta) {
      out_meta[0] = rate;
      out_meta[1] = ch;
      out_meta[2] = frames;
      out_meta[3] = 1;
    }
    return wav_samples;
  }
  if (wav_rc == -1) {
    return moonbit_make_float_array_raw(0);
  }

  /* Fallback: lazy-dlopen GStreamer 1.0 pipeline on Linux */
  mbt_gst_ensure_dl();
  if (!s_gst.ready) {
    mbt_audio_set_err(
        "unsupported audio format (not WAV and GStreamer 1.0 unavailable)");
    return moonbit_make_float_array_raw(0);
  }

  uint8_t *copy = (uint8_t *)malloc((size_t)len);
  if (copy == NULL) {
    mbt_audio_set_err("out of memory copying compressed audio");
    return moonbit_make_float_array_raw(0);
  }
  memcpy(copy, ptr, (size_t)len);

  float *pcm = NULL;
  size_t pcm_len = 0;
  size_t pcm_cap = 0;
  int dec_rate = 0;
  int dec_ch = 0;
  int ok = 0;

  {
    LINUX_GIL_RELEASE_SCOPE;
    void *err = NULL;
    void *pipeline = s_gst.gst_parse_launch(
        "appsrc name=src ! decodebin ! audioconvert ! "
        "audio/x-raw,format=F32LE,layout=interleaved ! appsink name=sink "
        "sync=false",
        &err);
    if (err != NULL && s_gst.g_error_free != NULL) {
      s_gst.g_error_free(err);
      err = NULL;
    }
    if (pipeline != NULL) {
      void *src = s_gst.gst_bin_get_by_name(pipeline, "src");
      void *sink = s_gst.gst_bin_get_by_name(pipeline, "sink");
      void *bus = s_gst.gst_element_get_bus != NULL
                      ? s_gst.gst_element_get_bus(pipeline)
                      : NULL;
      if (src != NULL && sink != NULL) {
        void *gbuf = s_gst.gst_buffer_new_allocate(NULL, (size_t)len, NULL);
        if (gbuf != NULL) {
          s_gst.gst_buffer_fill(gbuf, 0, copy, (size_t)len);
          (void)s_gst.gst_app_src_push_buffer(src, gbuf);
          (void)s_gst.gst_app_src_end_of_stream(src);
          int state_rc =
              s_gst.gst_element_set_state(pipeline, 4 /* GST_STATE_PLAYING */);
          int had_error = (state_rc == 0 /* GST_STATE_CHANGE_FAILURE */);
          int idle_polls = 0;

          while (!had_error) {
            void *sample = NULL;
            if (s_gst.gst_app_sink_try_pull_sample != NULL) {
              sample = s_gst.gst_app_sink_try_pull_sample(
                  sink, 50ULL * 1000ULL * 1000ULL);
            } else {
              sample = s_gst.gst_app_sink_pull_sample(sink);
            }
            if (sample == NULL) {
              if (bus != NULL && s_gst.gst_bus_pop_filtered != NULL) {
                /* Check GST_MESSAGE_ERROR (1<<1 = 2) separately from
                 * GST_MESSAGE_EOS (1<<0 = 1) so decode errors are not
                 * misreported as clean EOS. */
                void *err_msg = s_gst.gst_bus_pop_filtered(bus, 2u);
                if (err_msg != NULL) {
                  s_gst.gst_mini_object_unref(err_msg);
                  had_error = 1;
                  break;
                }
                void *eos_msg = s_gst.gst_bus_pop_filtered(bus, 1u);
                if (eos_msg != NULL) {
                  s_gst.gst_mini_object_unref(eos_msg);
                  break;
                }
              }
              if (s_gst.gst_app_sink_is_eos != NULL &&
                  s_gst.gst_app_sink_is_eos(sink)) {
                break;
              }
              if (s_gst.gst_app_sink_try_pull_sample == NULL) {
                break;
              }
              idle_polls += 1;
              if (idle_polls >= 100) { /* 5s bounded timeout */
                had_error = 1;
                break;
              }
              continue;
            }
            idle_polls = 0;
            if (dec_rate == 0 || dec_ch == 0) {
              void *caps = s_gst.gst_sample_get_caps(sample);
              if (caps != NULL) {
                void *st = s_gst.gst_caps_get_structure(caps, 0);
                if (st != NULL) {
                  (void)s_gst.gst_structure_get_int(st, "rate", &dec_rate);
                  (void)s_gst.gst_structure_get_int(st, "channels", &dec_ch);
                }
              }
            }
            void *sbuf = s_gst.gst_sample_get_buffer(sample);
            if (sbuf != NULL) {
              size_t bsz = s_gst.gst_buffer_get_size(sbuf);
              size_t nfloats = bsz / sizeof(float);
              if (nfloats > 0) {
                if (pcm_len + nfloats > (size_t)INT32_MAX) {
                  s_gst.gst_mini_object_unref(sample);
                  had_error = 1;
                  break;
                }
                if (pcm_len + nfloats > pcm_cap) {
                  size_t next_cap = pcm_cap == 0 ? 16384u : pcm_cap * 2u;
                  while (next_cap < pcm_len + nfloats) {
                    next_cap *= 2u;
                  }
                  float *grown = (float *)realloc(pcm, next_cap * sizeof(float));
                  if (grown == NULL) {
                    s_gst.gst_mini_object_unref(sample);
                    free(pcm);
                    pcm = NULL;
                    pcm_len = 0;
                    had_error = 1;
                    break;
                  }
                  pcm = grown;
                  pcm_cap = next_cap;
                }
                (void)s_gst.gst_buffer_extract(sbuf, 0, pcm + pcm_len,
                                               nfloats * sizeof(float));
                pcm_len += nfloats;
              }
            }
            s_gst.gst_mini_object_unref(sample);
          }

          (void)s_gst.gst_element_set_state(pipeline, 1 /* GST_STATE_NULL */);
          if (!had_error && pcm != NULL && pcm_len > 0 && dec_rate > 0 &&
              dec_ch > 0) {
            ok = 1;
          }
        }
      }
      if (bus != NULL) {
        s_gst.gst_object_unref(bus);
      }
      if (src != NULL) {
        s_gst.gst_object_unref(src);
      }
      if (sink != NULL) {
        s_gst.gst_object_unref(sink);
      }
      s_gst.gst_object_unref(pipeline);
    }
  }

  free(copy);

  if (!ok || pcm == NULL || pcm_len == 0 ||
      pcm_len > (size_t)INT32_MAX) {
    free(pcm);
    mbt_audio_set_err("GStreamer failed to decode audio data");
    return moonbit_make_float_array_raw(0);
  }

  float *out = moonbit_make_float_array_raw((int32_t)pcm_len);
  memcpy(out, pcm, pcm_len * sizeof(float));
  free(pcm);

  if (has_meta) {
    out_meta[0] = (int32_t)dec_rate;
    out_meta[1] = (int32_t)dec_ch;
    out_meta[2] = (int32_t)(pcm_len / (size_t)dec_ch);
    out_meta[3] = 1;
  }
  return out;
}
