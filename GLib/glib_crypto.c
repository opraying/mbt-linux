/*
 * Headerless GLib crypto & POSIX CSPRNG shims.
 * No <glib.h> includes: macOS host builds and macOS->Linux zig cc cross-builds
 * work with zero sysroot.
 */
#define _GNU_SOURCE
#include <dlfcn.h>
#include <errno.h>
#include <fcntl.h>
#include <limits.h>
#include <moonbit.h>
#include <stddef.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

#include "../LinuxRuntime/runtime.h"

void g_free(void *mem);
char *g_key_file_to_data(void *key_file, size_t *length, void **error);
int32_t g_file_get_contents(const char *filename, char **contents,
                            size_t *length, void **error);
int32_t g_file_set_contents(const char *filename, const char *contents,
                            ptrdiff_t length, void **error);

void *g_checksum_new(int32_t checksum_type);
void g_checksum_update(void *checksum, const uint8_t *data, ptrdiff_t length);
void g_checksum_get_digest(void *checksum, uint8_t *buffer, size_t *digest_len);
void g_checksum_free(void *checksum);

void *g_hmac_new(int32_t digest_type, const uint8_t *key, size_t key_len);
void g_hmac_update(void *hmac, const uint8_t *data, ptrdiff_t length);
void g_hmac_get_digest(void *hmac, uint8_t *buffer, size_t *digest_len);
void g_hmac_unref(void *hmac);

static void mbt_glib_secure_zero(void *p, size_t n) {
  if (p == NULL || n == 0) return;
  volatile uint8_t *vp = (volatile uint8_t *)p;
  for (size_t i = 0; i < n; i++) {
    vp[i] = 0;
  }
}

MOONBIT_FFI_EXPORT int32_t mbt_glib_checksum_bytes(int32_t alg,
                                                 const uint8_t *data_ptr,
                                                 int32_t len,
                                                 uint8_t *out_ptr,
                                                 int32_t expected_len) {
  if (out_ptr == NULL || len < 0 || expected_len <= 0) {
    return -1;
  }
  if ((int32_t)Moonbit_array_length(out_ptr) < expected_len) {
    return -1;
  }
  if (len > 0 &&
      (data_ptr == NULL || (int32_t)Moonbit_array_length(data_ptr) < len)) {
    return -1;
  }
  uint8_t stack_in[1024];
  uint8_t *heap_in = NULL;
  const uint8_t *in_buf = stack_in;
  if (len > 0) {
    if ((size_t)len <= sizeof(stack_in)) {
      memcpy(stack_in, data_ptr, (size_t)len);
    } else {
      heap_in = (uint8_t *)malloc((size_t)len);
      if (heap_in == NULL) {
        return -1;
      }
      memcpy(heap_in, data_ptr, (size_t)len);
      in_buf = heap_in;
    }
  }
  uint8_t stack_out[128];
  uint8_t *heap_out = NULL;
  uint8_t *digest_buf = stack_out;
  if ((size_t)expected_len > sizeof(stack_out)) {
    heap_out = (uint8_t *)malloc((size_t)expected_len);
    if (heap_out == NULL) {
      free(heap_in);
      return -1;
    }
    digest_buf = heap_out;
  }
  size_t digest_len = (size_t)expected_len;
  int ok = 0;
  {
    LINUX_GIL_RELEASE_SCOPE;
    void *cs = g_checksum_new(alg);
    if (cs != NULL) {
      if (len > 0) {
        g_checksum_update(cs, in_buf, (ptrdiff_t)len);
      }
      g_checksum_get_digest(cs, digest_buf, &digest_len);
      g_checksum_free(cs);
      ok = (digest_len == (size_t)expected_len);
    }
  }
  free(heap_in);
  if (ok) {
    memcpy(out_ptr, digest_buf, (size_t)expected_len);
  }
  free(heap_out);
  return ok ? 0 : -1;
}

MOONBIT_FFI_EXPORT int32_t mbt_glib_sha256_bytes(const uint8_t *data_ptr,
                                                 int32_t len,
                                                 uint8_t *out32_ptr) {
  /* G_CHECKSUM_SHA256 = 2 */
  return mbt_glib_checksum_bytes(2, data_ptr, len, out32_ptr, 32);
}

MOONBIT_FFI_EXPORT int32_t mbt_glib_sha512_bytes(const uint8_t *data_ptr,
                                                 int32_t len,
                                                 uint8_t *out64_ptr) {
  /* G_CHECKSUM_SHA512 = 3 */
  return mbt_glib_checksum_bytes(3, data_ptr, len, out64_ptr, 64);
}

MOONBIT_FFI_EXPORT int32_t mbt_glib_hmac_bytes(int32_t alg,
                                             const uint8_t *key_ptr,
                                             int32_t key_len,
                                             const uint8_t *data_ptr,
                                             int32_t data_len,
                                             uint8_t *out_ptr,
                                             int32_t expected_len) {
  if (out_ptr == NULL || key_len < 0 || data_len < 0 || expected_len <= 0) {
    return -1;
  }
  if ((int32_t)Moonbit_array_length(out_ptr) < expected_len) {
    return -1;
  }
  if (key_len > 0 &&
      (key_ptr == NULL || (int32_t)Moonbit_array_length(key_ptr) < key_len)) {
    return -1;
  }
  if (data_len > 0 &&
      (data_ptr == NULL || (int32_t)Moonbit_array_length(data_ptr) < data_len)) {
    return -1;
  }
  uint8_t stack_key[256];
  uint8_t *heap_key = NULL;
  uint8_t *key_buf = stack_key;
  static const uint8_t empty_key = 0;
  const uint8_t *key = &empty_key;
  if (key_len > 0) {
    if ((size_t)key_len <= sizeof(stack_key)) {
      memcpy(stack_key, key_ptr, (size_t)key_len);
      key = stack_key;
    } else {
      heap_key = (uint8_t *)malloc((size_t)key_len);
      if (heap_key == NULL) {
        return -1;
      }
      memcpy(heap_key, key_ptr, (size_t)key_len);
      key_buf = heap_key;
      key = heap_key;
    }
  }
  uint8_t stack_in[1024];
  uint8_t *heap_in = NULL;
  const uint8_t *in_buf = stack_in;
  if (data_len > 0) {
    if ((size_t)data_len <= sizeof(stack_in)) {
      memcpy(stack_in, data_ptr, (size_t)data_len);
    } else {
      heap_in = (uint8_t *)malloc((size_t)data_len);
      if (heap_in == NULL) {
        if (key_len > 0) mbt_glib_secure_zero(key_buf, (size_t)key_len);
        free(heap_key);
        return -1;
      }
      memcpy(heap_in, data_ptr, (size_t)data_len);
      in_buf = heap_in;
    }
  }
  uint8_t stack_out[128];
  uint8_t *heap_out = NULL;
  uint8_t *digest_buf = stack_out;
  if ((size_t)expected_len > sizeof(stack_out)) {
    heap_out = (uint8_t *)malloc((size_t)expected_len);
    if (heap_out == NULL) {
      if (key_len > 0) mbt_glib_secure_zero(key_buf, (size_t)key_len);
      free(heap_key);
      free(heap_in);
      return -1;
    }
    digest_buf = heap_out;
  }
  size_t digest_len = (size_t)expected_len;
  int ok = 0;
  {
    LINUX_GIL_RELEASE_SCOPE;
    void *hmac = g_hmac_new(alg, key, (size_t)key_len);
    if (hmac != NULL) {
      if (data_len > 0) {
        g_hmac_update(hmac, in_buf, (ptrdiff_t)data_len);
      }
      g_hmac_get_digest(hmac, digest_buf, &digest_len);
      g_hmac_unref(hmac);
      ok = (digest_len == (size_t)expected_len);
    }
  }
  if (key_len > 0) mbt_glib_secure_zero(key_buf, (size_t)key_len);
  free(heap_key);
  free(heap_in);
  if (ok) {
    memcpy(out_ptr, digest_buf, (size_t)expected_len);
  }
  free(heap_out);
  return ok ? 0 : -1;
}

MOONBIT_FFI_EXPORT int32_t mbt_glib_hmac_sha256_bytes(const uint8_t *key_ptr,
                                                      int32_t key_len,
                                                      const uint8_t *data_ptr,
                                                      int32_t data_len,
                                                      uint8_t *out32_ptr) {
  /* G_CHECKSUM_SHA256 = 2 */
  return mbt_glib_hmac_bytes(2, key_ptr, key_len, data_ptr, data_len, out32_ptr, 32);
}

MOONBIT_FFI_EXPORT int32_t mbt_linux_random_bytes(uint8_t *out_ptr,
                                                  int32_t len) {
  if (len < 0) {
    return -1;
  }
  if (len == 0) {
    return 0;
  }
  if (out_ptr == NULL || (int32_t)Moonbit_array_length(out_ptr) < len) {
    return -1;
  }
  uint8_t stack_buf[256];
  uint8_t *heap_buf = NULL;
  uint8_t *tmp = stack_buf;
  size_t total = (size_t)len;
  if (total > sizeof(stack_buf)) {
    heap_buf = (uint8_t *)malloc(total);
    if (heap_buf == NULL) {
      return -1;
    }
    tmp = heap_buf;
  }
  int ok = 0;
  {
    LINUX_GIL_RELEASE_SCOPE;
    int fd;
    do {
      fd = open("/dev/urandom", O_RDONLY | O_CLOEXEC);
    } while (fd < 0 && errno == EINTR);
    if (fd >= 0) {
      size_t off = 0;
      ok = 1;
      while (off < total) {
        ssize_t n = read(fd, tmp + off, total - off);
        if (n < 0) {
          if (errno == EINTR) {
            continue;
          }
          ok = 0;
          break;
        }
        if (n == 0) {
          ok = 0;
          break;
        }
        off += (size_t)n;
      }
      close(fd);
    }
  }
  if (ok) {
    memcpy(out_ptr, tmp, total);
  }
  mbt_glib_secure_zero(tmp, total);
  free(heap_buf);
  return ok ? 0 : -1;
}

MOONBIT_FFI_EXPORT moonbit_bytes_t mbt_glib_key_file_to_bytes(void *kf_h) {
  void *kf = linux_unwrap_boxed(kf_h);
  if (kf == NULL) {
    return moonbit_make_bytes_raw(0);
  }
  size_t length = 0;
  void *gerr = NULL;
  char *data = NULL;
  {
    int32_t tok = linux_gil_release();
    data = g_key_file_to_data(kf, &length, &gerr);
    linux_gil_restore_ptr(&tok);
  }
  linux_stash_gerror(gerr);
  if (data == NULL || length > (size_t)INT32_MAX) {
    g_free(data);
    return moonbit_make_bytes_raw(0);
  }
  moonbit_bytes_t out = moonbit_make_bytes_raw((int32_t)length);
  if (length > 0) {
    memcpy(out, data, length);
  }
  g_free(data);
  return out;
}

MOONBIT_FFI_EXPORT moonbit_bytes_t mbt_glib_file_get_contents(
    moonbit_string_t filename) {
  LINUX_STR_TMP(path, filename);
  if (path == NULL) {
    return moonbit_make_bytes_raw(0);
  }
  char *data = NULL;
  size_t length = 0;
  void *gerr = NULL;
  int32_t ok = 0;
  {
    int32_t tok = linux_gil_release();
    ok = g_file_get_contents(path, &data, &length, &gerr);
    linux_gil_restore_ptr(&tok);
  }
  linux_stash_gerror(gerr);
  if (!ok || data == NULL || length > (size_t)INT32_MAX) {
    g_free(data);
    return moonbit_make_bytes_raw(0);
  }
  moonbit_bytes_t out = moonbit_make_bytes_raw((int32_t)length);
  if (length > 0) {
    memcpy(out, data, length);
  }
  g_free(data);
  return out;
}

MOONBIT_FFI_EXPORT int32_t mbt_glib_file_set_contents_slice(
    moonbit_string_t filename, moonbit_bytes_t data, int32_t off, int32_t len) {
  LINUX_STR_TMP(path, filename);
  if (path == NULL) {
    return 0;
  }
  int32_t total = data != NULL ? Moonbit_array_length(data) : 0;
  if (off < 0) off = 0;
  if (len < 0) len = 0;
  if (off > total) off = total;
  if (len > total - off) len = total - off;
  uint8_t stack_buf[4096];
  uint8_t *heap_buf = NULL;
  const char *ptr = "";
  if (len > 0 && data != NULL) {
    if ((size_t)len <= sizeof(stack_buf)) {
      memcpy(stack_buf, (const uint8_t *)data + off, (size_t)len);
      ptr = (const char *)stack_buf;
    } else {
      heap_buf = (uint8_t *)malloc((size_t)len);
      if (heap_buf == NULL) {
        return 0;
      }
      memcpy(heap_buf, (const uint8_t *)data + off, (size_t)len);
      ptr = (const char *)heap_buf;
    }
  }
  void *gerr = NULL;
  int32_t ok = 0;
  {
    int32_t tok = linux_gil_release();
    ok = g_file_set_contents(path, ptr, (ptrdiff_t)len, &gerr);
    linux_gil_restore_ptr(&tok);
  }
  free(heap_buf);
  linux_stash_gerror(gerr);
  return ok ? 1 : 0;
}

MOONBIT_FFI_EXPORT void *mbt_glib_uname_info(void) {
  typedef int (*fn_uname_t)(void *);
  fn_uname_t fn = (fn_uname_t)dlsym(RTLD_DEFAULT, "uname");
  if (fn == NULL) {
    return linux_null_strv();
  }
#if defined(__linux__)
  char buf[6][65];
  memset(buf, 0, sizeof(buf));
  if (fn(buf) != 0) {
    return linux_null_strv();
  }
  buf[0][64] = '\0';
  buf[2][64] = '\0';
  buf[4][64] = '\0';
  const char *fields[3] = {buf[0], buf[2], buf[4]};
  return linux_strv_n_to_mbt(fields, 3, 0);
#elif defined(__APPLE__)
  char buf[6][256];
  memset(buf, 0, sizeof(buf));
  if (fn(buf) != 0) {
    return linux_null_strv();
  }
  buf[0][255] = '\0';
  buf[2][255] = '\0';
  buf[4][255] = '\0';
  const char *fields[3] = {buf[0], buf[2], buf[4]};
  return linux_strv_n_to_mbt(fields, 3, 0);
#else
  return linux_null_strv();
#endif
}

MOONBIT_FFI_EXPORT moonbit_string_t mbt_glib_executable_path(void) {
#if defined(__linux__)
  size_t cap = 1024;
  for (;;) {
    char *buf = (char *)malloc(cap);
    if (buf == NULL) {
      return linux_null_string();
    }
    ssize_t n = readlink("/proc/self/exe", buf, cap - 1);
    if (n < 0) {
      free(buf);
      return linux_null_string();
    }
    if ((size_t)n < cap - 1) {
      buf[n] = '\0';
      moonbit_string_t s = linux_utf8_to_string(buf, 0);
      free(buf);
      return s;
    }
    free(buf);
    if (cap >= 65536) {
      return linux_null_string();
    }
    cap *= 2;
  }
#elif defined(__APPLE__)
  typedef int (*fn_ns_get_exe_t)(char *, uint32_t *);
  fn_ns_get_exe_t fn =
      (fn_ns_get_exe_t)dlsym(RTLD_DEFAULT, "_NSGetExecutablePath");
  if (fn == NULL) {
    return linux_null_string();
  }
  uint32_t size = 1024;
  char *buf = (char *)malloc((size_t)size);
  if (buf == NULL) {
    return linux_null_string();
  }
  if (fn(buf, &size) != 0) {
    if (size == 0 || size > 65536) {
      free(buf);
      return linux_null_string();
    }
    char *bigger = (char *)realloc(buf, (size_t)size + 1);
    if (bigger == NULL) {
      free(buf);
      return linux_null_string();
    }
    buf = bigger;
    if (fn(buf, &size) != 0) {
      free(buf);
      return linux_null_string();
    }
  }
  if (buf[0] == '\0') {
    free(buf);
    return linux_null_string();
  }
  moonbit_string_t s = linux_utf8_to_string(buf, 0);
  free(buf);
  return s;
#else
  return linux_null_string();
#endif
}
