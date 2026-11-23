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
#include <stddef.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>

int32_t linux_gil_release(void);
void linux_gil_restore_ptr(int32_t *token);
#define LINUX_GIL_RELEASE_SCOPE                                                \
  int32_t linux_gil_tok_ __attribute__((cleanup(linux_gil_restore_ptr),        \
                                        unused)) = linux_gil_release()

char *linux_string_to_utf8(moonbit_string_t s);
moonbit_string_t linux_utf8_to_string_nonnull(const char *p,
                                              int32_t free_after);
const void *linux_bytes_ptr(moonbit_bytes_t b);
size_t linux_bytes_len(moonbit_bytes_t b);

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
#define MBT_PA_SAMPLE_FLOAT32LE 5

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
    if (be == MBT_AUDIO_BACKEND_PULSE && pa != NULL) {
      int err = 0;
      (void)s_dl.pa_simple_write(pa, chunk, chunk_samples * sizeof(float),
                                 &err);
      if (s_dl.pa_simple_get_latency != NULL) {
        uint64_t pa_lat = s_dl.pa_simple_get_latency(pa, &err);
        if (pa_lat != (uint64_t)-1) {
          lat_us = pa_lat +
                   ((uint64_t)remaining * 1000000ULL) / (uint64_t)st->sample_rate;
        }
      }
    } else if (be == MBT_AUDIO_BACKEND_ALSA && alsa != NULL) {
      long w = s_dl.snd_pcm_writei(alsa, chunk, (unsigned long)period);
      if (w == -EPIPE) {
        s_dl.snd_pcm_prepare(alsa);
        (void)s_dl.snd_pcm_writei(alsa, chunk, (unsigned long)period);
      }
    } else {
      uint64_t period_ns =
          ((uint64_t)period * 1000000000ULL) / (uint64_t)st->sample_rate;
      if (period_ns > 10000000ULL) {
        period_ns = 10000000ULL;
      }
      mbt_sleep_ns(period_ns);
    }

    pthread_mutex_lock(&st->mu);
    if (st->state == MBT_AUDIO_STATE_RUNNING) {
      st->played_frames += (uint64_t)period;
      st->last_latency_us = lat_us;
    }
    pthread_mutex_unlock(&st->mu);
  }

  free(chunk);
  return NULL;
}

static void mbt_audio_destroy_stream(mbt_audio_stream_t *st) {
  if (st == NULL) {
    return;
  }
  pthread_mutex_lock(&st->mu);
  st->state = MBT_AUDIO_STATE_CLOSED;
  pthread_cond_broadcast(&st->cond);
  int started = st->thread_started;
  st->thread_started = 0;
  pthread_mutex_unlock(&st->mu);

  {
    LINUX_GIL_RELEASE_SCOPE;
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
  }
  pthread_cond_destroy(&st->cond);
  pthread_mutex_destroy(&st->mu);
  free(st->ring);
  free(st);
}

static void mbt_audio_stream_finalize(void *obj) {
  mbt_audio_box_t *box = (mbt_audio_box_t *)obj;
  if (box->stream != NULL) {
    mbt_audio_destroy_stream(box->stream);
    box->stream = NULL;
  }
}

MOONBIT_FFI_EXPORT int32_t mbt_audio_is_null(void *p) { return p == NULL ? 1 : 0; }

MOONBIT_FFI_EXPORT void *mbt_audio_assume_stream(void *p) { return p; }

MOONBIT_FFI_EXPORT void mbt_audio_keep_alive_stream(void *h) { (void)h; }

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

  char *app_u = linux_string_to_utf8(app_name);
  char *stream_u = linux_string_to_utf8(stream_name);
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

  free(app_u);
  free(stream_u);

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
    mbt_audio_destroy_stream(st);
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
  mbt_audio_box_t *box = (mbt_audio_box_t *)h;
  if (box == NULL || box->stream == NULL) {
    return -1;
  }
  if (samples == NULL || sample_count <= 0) {
    return 0;
  }
  int32_t ch = box->stream->channels;
  int32_t req_frames = sample_count / ch;
  return mbt_audio_push_frames_impl(box->stream, samples, req_frames);
}

MOONBIT_FFI_EXPORT int32_t mbt_audio_stream_push_f32_bytes(
    void *h, moonbit_bytes_t pcm_bytes) {
  mbt_audio_box_t *box = (mbt_audio_box_t *)h;
  if (box == NULL || box->stream == NULL) {
    return -1;
  }
  if (pcm_bytes == NULL) {
    return 0;
  }
  const void *ptr = linux_bytes_ptr(pcm_bytes);
  size_t len = linux_bytes_len(pcm_bytes);
  size_t frame_bytes = (size_t)box->stream->channels * sizeof(float);
  if (ptr == NULL || frame_bytes == 0 || len < frame_bytes) {
    return 0;
  }
  size_t req_frames = len / frame_bytes;
  if (req_frames > (size_t)INT32_MAX) {
    req_frames = (size_t)INT32_MAX;
  }
  return mbt_audio_push_frames_impl(box->stream, (const float *)ptr,
                                    (int32_t)req_frames);
}

MOONBIT_FFI_EXPORT int32_t mbt_audio_stream_set_state(void *h,
                                                      int32_t new_state) {
  mbt_audio_box_t *box = (mbt_audio_box_t *)h;
  if (box == NULL || box->stream == NULL) {
    return 0;
  }
  mbt_audio_stream_t *st = box->stream;
  pthread_mutex_lock(&st->mu);
  if (st->state == MBT_AUDIO_STATE_CLOSED) {
    pthread_mutex_unlock(&st->mu);
    return 0;
  }
  if (new_state == MBT_AUDIO_STATE_SUSPENDED &&
      st->state == MBT_AUDIO_STATE_RUNNING) {
    st->flush_requested = 1;
  }
  st->state = new_state;
  pthread_cond_broadcast(&st->cond);
  pthread_mutex_unlock(&st->mu);
  return 1;
}

MOONBIT_FFI_EXPORT void mbt_audio_stream_clear_buffer(void *h) {
  mbt_audio_box_t *box = (mbt_audio_box_t *)h;
  if (box == NULL || box->stream == NULL) {
    return;
  }
  mbt_audio_stream_t *st = box->stream;
  pthread_mutex_lock(&st->mu);
  st->read_pos = 0;
  st->write_pos = 0;
  st->buffered_frames = 0;
  st->flush_requested = 1;
  pthread_mutex_unlock(&st->mu);
}

MOONBIT_FFI_EXPORT void mbt_audio_stream_close(void *h) {
  mbt_audio_box_t *box = (mbt_audio_box_t *)h;
  if (box == NULL || box->stream == NULL) {
    return;
  }
  mbt_audio_stream_t *st = box->stream;
  box->stream = NULL;
  mbt_audio_destroy_stream(st);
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
  mbt_audio_box_t *box = (mbt_audio_box_t *)h;
  if (box == NULL || box->stream == NULL) {
    if (out_i32 != NULL) {
      out_i32[0] = MBT_AUDIO_STATE_CLOSED;
      out_i32[1] = 0;
      out_i32[2] = 0;
      out_i32[3] = 0;
    }
    if (out_u64 != NULL) {
      out_u64[0] = 0;
      out_u64[1] = 0;
      out_u64[2] = 0;
      out_u64[3] = 0;
    }
    return;
  }
  mbt_audio_stream_t *st = box->stream;
  pthread_mutex_lock(&st->mu);
  if (out_i32 != NULL) {
    out_i32[0] = st->state;
    out_i32[1] = st->backend;
    out_i32[2] = (int32_t)st->buffered_frames;
    out_i32[3] = (int32_t)st->cap_frames;
  }
  if (out_u64 != NULL) {
    out_u64[0] = st->played_frames;
    out_u64[1] = st->written_frames;
    out_u64[2] = st->underruns;
    out_u64[3] = st->last_latency_us;
  }
  pthread_mutex_unlock(&st->mu);
}
