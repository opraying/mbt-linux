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

int32_t linux_gil_release(void);
void linux_gil_restore_ptr(int32_t *token);
void *linux_unwrap_boxed(void *wrapped);
void linux_stash_gerror(void *gerror);
char *linux_string_to_utf8(moonbit_string_t s);
moonbit_string_t linux_utf8_to_string(const char *p, int32_t free_after);
moonbit_string_t linux_null_string(void);
void *linux_null_strv(void);
void *linux_strv_n_to_mbt(const char *const *p, size_t n, int32_t transfer_mode);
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

MOONBIT_FFI_EXPORT int32_t mbt_glib_checksum_bytes(int32_t alg,
                                                 const uint8_t *data_ptr,
                                                 int32_t len,
                                                 uint8_t *out_ptr,
                                                 int32_t expected_len) {
  if (out_ptr == NULL || len < 0 || expected_len <= 0) {
    return -1;
  }
  void *cs = g_checksum_new(alg);
  if (cs == NULL) {
    return -1;
  }
  if (len > 0 && data_ptr != NULL) {
    g_checksum_update(cs, data_ptr, (ptrdiff_t)len);
  }
  size_t digest_len = (size_t)expected_len;
  g_checksum_get_digest(cs, out_ptr, &digest_len);
  g_checksum_free(cs);
  return digest_len == (size_t)expected_len ? 0 : -1;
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
  static const uint8_t empty_key = 0;
  const uint8_t *key = (key_len > 0 && key_ptr != NULL) ? key_ptr : &empty_key;
  void *hmac = g_hmac_new(alg, key, (size_t)key_len);
  if (hmac == NULL) {
    return -1;
  }
  if (data_len > 0 && data_ptr != NULL) {
    g_hmac_update(hmac, data_ptr, (ptrdiff_t)data_len);
  }
  size_t digest_len = (size_t)expected_len;
  g_hmac_get_digest(hmac, out_ptr, &digest_len);
  g_hmac_unref(hmac);
  return digest_len == (size_t)expected_len ? 0 : -1;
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
  if (out_ptr == NULL) {
    return -1;
  }
  int fd;
  do {
    fd = open("/dev/urandom", O_RDONLY);
  } while (fd < 0 && errno == EINTR);
  if (fd < 0) {
    return -1;
  }
  size_t off = 0;
  size_t total = (size_t)len;
  while (off < total) {
    ssize_t n = read(fd, out_ptr + off, total - off);
    if (n < 0) {
      if (errno == EINTR) {
        continue;
      }
      close(fd);
      return -1;
    }
    if (n == 0) {
      close(fd);
      return -1;
    }
    off += (size_t)n;
  }
  close(fd);
  return 0;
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
  char *path = linux_string_to_utf8(filename);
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
  free(path);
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
  char *path = linux_string_to_utf8(filename);
  if (path == NULL) {
    return 0;
  }
  int32_t total = data != NULL ? Moonbit_array_length(data) : 0;
  if (off < 0) off = 0;
  if (len < 0) len = 0;
  if (off > total) off = total;
  if (len > total - off) len = total - off;
  const char *ptr =
      (len > 0 && data != NULL) ? (const char *)((const uint8_t *)data + off) : "";
  void *gerr = NULL;
  int32_t ok = 0;
  {
    int32_t tok = linux_gil_release();
    ok = g_file_set_contents(path, ptr, (ptrdiff_t)len, &gerr);
    linux_gil_restore_ptr(&tok);
  }
  free(path);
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
