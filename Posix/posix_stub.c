/*
 * Zero-GTK / zero-GLib POSIX primitives for opraying/linux/Posix.
 * Pure libc only (0 pkg-config flags, 0 extra DT_NEEDED entries).
 */
#if defined(__APPLE__) && !defined(_DARWIN_C_SOURCE)
#define _DARWIN_C_SOURCE
#endif
#if !defined(_WIN32) && !defined(_GNU_SOURCE)
#define _GNU_SOURCE
#endif
#if !defined(_WIN32) && !defined(_POSIX_C_SOURCE)
#define _POSIX_C_SOURCE 200809L
#endif
#if !defined(_WIN32) && !defined(_XOPEN_SOURCE)
#define _XOPEN_SOURCE 600
#endif

#include <errno.h>
#include <limits.h>
#include <moonbit.h>
#include <stdatomic.h>
#include <stddef.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#ifndef _WIN32
#include <arpa/inet.h>
#include <dirent.h>
#include <dlfcn.h>
#include <fcntl.h>
#include <netdb.h>
#include <netinet/in.h>
#include <pthread.h>
#include <sys/ioctl.h>
#include <sys/socket.h>
#include <sys/stat.h>
#include <sys/types.h>
#include <sys/un.h>
#include <termios.h>
#include <unistd.h>
#if defined(__APPLE__)
#include <util.h>
#endif

/* Optional MoonBit GIL hooks resolved lazily without linking LinuxRuntime.
 * On ELF/Linux, static linking does not export executable symbols to dlsym
 * unless -rdynamic is set, so we also declare weak references that resolve
 * directly when LinuxRuntime is linked and stay NULL in standalone Posix
 * binaries. */
#if defined(__ELF__) || defined(__linux__)
extern int32_t linux_gil_release(void) __attribute__((weak));
extern void linux_gil_restore_ptr(int32_t *token) __attribute__((weak));
#endif

typedef int32_t (*mbt_posix_gil_release_fn)(void);
typedef void (*mbt_posix_gil_restore_ptr_fn)(int32_t *);
static pthread_once_t mbt_posix_gil_once = PTHREAD_ONCE_INIT;
static mbt_posix_gil_release_fn mbt_posix_gil_release_sym = NULL;
static mbt_posix_gil_restore_ptr_fn mbt_posix_gil_restore_ptr_sym = NULL;

static void mbt_posix_gil_init_once(void) {
#if defined(__ELF__) || defined(__linux__)
  mbt_posix_gil_release_fn w_rel = linux_gil_release;
  mbt_posix_gil_restore_ptr_fn w_res = linux_gil_restore_ptr;
  if (w_rel != NULL && w_res != NULL) {
    mbt_posix_gil_release_sym = w_rel;
    mbt_posix_gil_restore_ptr_sym = w_res;
    return;
  }
#endif
  mbt_posix_gil_release_fn d_rel =
      (mbt_posix_gil_release_fn)dlsym(RTLD_DEFAULT, "linux_gil_release");
  mbt_posix_gil_restore_ptr_fn d_res =
      (mbt_posix_gil_restore_ptr_fn)dlsym(RTLD_DEFAULT, "linux_gil_restore_ptr");
  if (d_rel != NULL && d_res != NULL) {
    mbt_posix_gil_release_sym = d_rel;
    mbt_posix_gil_restore_ptr_sym = d_res;
  }
}

static inline int32_t mbt_posix_gil_release(void) {
  pthread_once(&mbt_posix_gil_once, mbt_posix_gil_init_once);
  if (mbt_posix_gil_release_sym != NULL) {
    return mbt_posix_gil_release_sym();
  }
  return 0;
}

static inline void mbt_posix_gil_restore_ptr(int32_t *token) {
  if (mbt_posix_gil_restore_ptr_sym != NULL) {
    mbt_posix_gil_restore_ptr_sym(token);
  }
}

#define MBT_POSIX_GIL_RELEASE_SCOPE                                            \
  int32_t mbt_posix_gil_tok_ __attribute__((                                   \
      cleanup(mbt_posix_gil_restore_ptr), unused)) = mbt_posix_gil_release()
#endif

static _Thread_local int32_t mbt_posix_tls_errno = 0;

MOONBIT_FFI_EXPORT int32_t mbt_posix_last_errno(void) {
  return mbt_posix_tls_errno;
}

MOONBIT_FFI_EXPORT __attribute__((noinline)) void mbt_posix_keep_alive(
    void *obj) {
  __asm__ volatile("" : : "r"(obj) : "memory");
}

/* --- UTF-16LE (MoonBit String) <-> NUL-terminated UTF-8 (malloc) -------- */

static char *mbt_posix_str_to_utf8(moonbit_string_t s) {
  if (s == NULL) {
    mbt_posix_tls_errno = EINVAL;
    return NULL;
  }
  int32_t n = (int32_t)Moonbit_array_length(s);
  size_t cap = (size_t)n * 3 + 1;
  char *out = (char *)malloc(cap);
  if (out == NULL) {
    mbt_posix_tls_errno = ENOMEM;
    return NULL;
  }
  size_t o = 0;
  for (int32_t i = 0; i < n; i++) {
    uint32_t c = s[i];
    if (c == 0) {
      free(out);
      mbt_posix_tls_errno = EINVAL;
      return NULL;
    }
    if (c < 0x80) {
      out[o++] = (char)c;
      continue;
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
  out[o] = '\0';
  return out;
}

static int mbt_posix_utf8_next(const unsigned char *p, size_t left, uint32_t *cp) {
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

static moonbit_string_t mbt_posix_utf8_to_str(const char *p) {
  if (p == NULL) {
    return moonbit_make_string_raw(0);
  }
  size_t len = strlen(p);
  const unsigned char *u = (const unsigned char *)p;
  size_t units = 0;
  for (size_t i = 0; i < len;) {
    uint32_t cp;
    i += (size_t)mbt_posix_utf8_next(u + i, len - i, &cp);
    units += cp >= 0x10000 ? 2 : 1;
  }
  moonbit_string_t out = moonbit_make_string_raw((int32_t)units);
  size_t o = 0;
  for (size_t i = 0; i < len;) {
    uint32_t cp;
    i += (size_t)mbt_posix_utf8_next(u + i, len - i, &cp);
    if (cp >= 0x10000) {
      cp -= 0x10000;
      out[o++] = (uint16_t)(0xD800 + (cp >> 10));
      out[o++] = (uint16_t)(0xDC00 + (cp & 0x3FF));
    } else {
      out[o++] = (uint16_t)cp;
    }
  }
  return out;
}

MOONBIT_FFI_EXPORT moonbit_string_t mbt_posix_strerror(int32_t err) {
#ifdef _WIN32
  char buf[256];
  if (strerror_s(buf, sizeof(buf), (int)err) == 0) {
    buf[sizeof(buf) - 1] = '\0';
    return mbt_posix_utf8_to_str(buf);
  }
  return mbt_posix_utf8_to_str("unknown error");
#elif defined(__GLIBC__) && defined(_GNU_SOURCE) && !defined(__APPLE__)
  char buf[256];
  buf[0] = '\0';
  const char *msg = strerror_r((int)err, buf, sizeof(buf));
  return mbt_posix_utf8_to_str(msg != NULL ? msg : "unknown error");
#else
  char buf[256];
  buf[0] = '\0';
  if (strerror_r((int)err, buf, sizeof(buf)) == 0 && buf[0] != '\0') {
    buf[sizeof(buf) - 1] = '\0';
    return mbt_posix_utf8_to_str(buf);
  }
  return mbt_posix_utf8_to_str("unknown error");
#endif
}

/* --- GC-tracked fd & DIR boxes ------------------------------------------ */

typedef struct {
  _Atomic int fd;
  int32_t _pad; /* Keep external-object payload a multiple of sizeof(void *). */
} mbt_posix_fd_box_t;
_Static_assert(sizeof(mbt_posix_fd_box_t) % sizeof(void *) == 0,
               "mbt_posix_fd_box_t must be pointer-size aligned");

static void mbt_posix_fd_finalize(void *ptr) {
  mbt_posix_fd_box_t *b = (mbt_posix_fd_box_t *)ptr;
#ifndef _WIN32
  if (b != NULL) {
    int fd = atomic_exchange_explicit(&b->fd, -1, memory_order_acq_rel);
    if (fd >= 0) {
      close(fd);
    }
  }
#else
  (void)b;
#endif
}

static void *mbt_posix_make_fd_box(int fd) {
  mbt_posix_fd_box_t *b = (mbt_posix_fd_box_t *)moonbit_make_external_object(
      mbt_posix_fd_finalize, sizeof(mbt_posix_fd_box_t));
  atomic_init(&b->fd, fd);
  return b;
}

MOONBIT_FFI_EXPORT int32_t mbt_posix_fd_get(void *box) {
  mbt_posix_fd_box_t *b = (mbt_posix_fd_box_t *)box;
  return b != NULL
             ? (int32_t)atomic_load_explicit(&b->fd, memory_order_acquire)
             : -1;
}

MOONBIT_FFI_EXPORT void mbt_posix_fd_close(void *box) {
  mbt_posix_fd_box_t *b = (mbt_posix_fd_box_t *)box;
#ifndef _WIN32
  if (b != NULL) {
    int fd = atomic_exchange_explicit(&b->fd, -1, memory_order_acq_rel);
    if (fd >= 0) {
      close(fd);
    }
  }
#else
  (void)b;
#endif
}

#ifndef _WIN32
typedef struct {
  pthread_mutex_t mu;
  DIR *dir;
} mbt_posix_dir_box_t;

static void mbt_posix_dir_finalize(void *ptr) {
  mbt_posix_dir_box_t *b = (mbt_posix_dir_box_t *)ptr;
  if (b != NULL) {
    if (b->dir != NULL) {
      closedir(b->dir);
      b->dir = NULL;
    }
    pthread_mutex_destroy(&b->mu);
  }
}

static void set_cloexec(int fd) {
  int flags = fcntl(fd, F_GETFD);
  if (flags >= 0) {
    (void)fcntl(fd, F_SETFD, flags | FD_CLOEXEC);
  }
}

static int mbt_posix_socket_cloexec(int domain, int type, int protocol) {
#ifdef SOCK_CLOEXEC
  int fd = socket(domain, type | SOCK_CLOEXEC, protocol);
  if (fd >= 0) {
    return fd;
  }
  if (errno != EINVAL && errno != EPROTOTYPE) {
    return -1;
  }
#endif
  int fd2 = socket(domain, type, protocol);
  if (fd2 >= 0) {
    set_cloexec(fd2);
  }
  return fd2;
}

static ssize_t write_full_fd(int fd, const uint8_t *ptr, size_t len) {
  size_t off = 0;
  while (off < len) {
    ssize_t n = write(fd, ptr + off, len - off);
    if (n < 0) {
      if (errno == EINTR) continue;
      return -1;
    }
    if (n == 0) {
      errno = EIO;
      return -1;
    }
    off += (size_t)n;
  }
  return (ssize_t)off;
}

static int32_t send_full_sock(int fd, const uint8_t *ptr, size_t len) {
  size_t off = 0;
  while (off < len) {
#ifdef MSG_NOSIGNAL
    ssize_t n = send(fd, ptr + off, len - off, MSG_NOSIGNAL);
#else
    ssize_t n = send(fd, ptr + off, len - off, 0);
#endif
    if (n < 0) {
      if (errno == EINTR) continue;
      return errno != 0 ? errno : EIO;
    }
    if (n == 0) {
      return EIO;
    }
    off += (size_t)n;
  }
  return 0;
}
#endif

/* --- File & directory operations ---------------------------------------- */

MOONBIT_FFI_EXPORT moonbit_bytes_t mbt_posix_read_file_bytes(moonbit_string_t path) {
  mbt_posix_tls_errno = 0;
#ifdef _WIN32
  (void)path;
  mbt_posix_tls_errno = ENOSYS;
  return moonbit_make_bytes_raw(0);
#else
  char *cpath = mbt_posix_str_to_utf8(path);
  if (cpath == NULL) {
    return moonbit_make_bytes_raw(0);
  }
  uint8_t *buf = NULL;
  size_t len = 0;
  int err = 0;
  {
    MBT_POSIX_GIL_RELEASE_SCOPE;
    int fd = open(cpath, O_RDONLY | O_CLOEXEC);
    if (fd < 0) {
      err = errno != 0 ? errno : EIO;
    } else {
      struct stat st;
      if (fstat(fd, &st) != 0) {
        err = errno != 0 ? errno : EIO;
        close(fd);
      } else {
        size_t cap = 4096;
        if (S_ISREG(st.st_mode) && st.st_size > 0 &&
            (uint64_t)st.st_size <= (uint64_t)INT32_MAX) {
          cap = (size_t)st.st_size;
        }
        buf = (uint8_t *)malloc(cap);
        if (buf == NULL) {
          err = ENOMEM;
          close(fd);
        } else {
          while (1) {
            if (len == cap) {
              size_t next_cap = cap <= SIZE_MAX / 2 ? cap * 2 : 0;
              if (next_cap == 0) {
                err = ENOMEM;
                break;
              }
              uint8_t *nb = (uint8_t *)realloc(buf, next_cap);
              if (nb == NULL) {
                err = ENOMEM;
                break;
              }
              buf = nb;
              cap = next_cap;
            }
            ssize_t n = read(fd, buf + len, cap - len);
            if (n < 0) {
              if (errno == EINTR) continue;
              err = errno != 0 ? errno : EIO;
              break;
            }
            if (n == 0) break;
            len += (size_t)n;
          }
          close(fd);
        }
      }
    }
  }
  free(cpath);
  if (err != 0) {
    free(buf);
    mbt_posix_tls_errno = err;
    return moonbit_make_bytes_raw(0);
  }
  if (len > (size_t)INT32_MAX) {
    free(buf);
    mbt_posix_tls_errno = EOVERFLOW;
    return moonbit_make_bytes_raw(0);
  }
  moonbit_bytes_t out = moonbit_make_bytes_raw((int32_t)len);
  if (len > 0) {
    memcpy(out, buf, len);
  }
  free(buf);
  return out;
#endif
}

MOONBIT_FFI_EXPORT int32_t mbt_posix_write_file_bytes(
    moonbit_string_t path, moonbit_bytes_t data, int32_t off, int32_t len) {
#ifdef _WIN32
  (void)path;
  (void)data;
  (void)off;
  (void)len;
  return ENOSYS;
#else
  if (off < 0 || len < 0 || data == NULL ||
      (size_t)off + (size_t)len > (size_t)Moonbit_array_length(data)) {
    return EINVAL;
  }
  char *cpath = mbt_posix_str_to_utf8(path);
  if (cpath == NULL) {
    return mbt_posix_tls_errno != 0 ? mbt_posix_tls_errno : EINVAL;
  }
  uint8_t stack_buf[4096];
  uint8_t *heap_buf = NULL;
  const uint8_t *src = stack_buf;
  if (len > 0) {
    if ((size_t)len <= sizeof(stack_buf)) {
      memcpy(stack_buf, (const uint8_t *)data + off, (size_t)len);
    } else {
      heap_buf = (uint8_t *)malloc((size_t)len);
      if (heap_buf == NULL) {
        free(cpath);
        return ENOMEM;
      }
      memcpy(heap_buf, (const uint8_t *)data + off, (size_t)len);
      src = heap_buf;
    }
  }
  int32_t err = 0;
  {
    MBT_POSIX_GIL_RELEASE_SCOPE;
    int fd = open(cpath, O_WRONLY | O_CREAT | O_TRUNC | O_CLOEXEC, 0644);
    if (fd < 0) {
      err = errno != 0 ? errno : EIO;
    } else {
      if (len > 0) {
        if (write_full_fd(fd, src, (size_t)len) < 0) {
          err = errno != 0 ? errno : EIO;
        }
      }
      if (close(fd) != 0 && err == 0) {
        err = errno != 0 ? errno : EIO;
      }
    }
  }
  free(heap_buf);
  free(cpath);
  return err;
#endif
}

MOONBIT_FFI_EXPORT int32_t mbt_posix_file_exists(moonbit_string_t path) {
#ifdef _WIN32
  (void)path;
  return 0;
#else
  char *cpath = mbt_posix_str_to_utf8(path);
  if (cpath == NULL) return 0;
  int ok = 0;
  {
    MBT_POSIX_GIL_RELEASE_SCOPE;
    struct stat st;
    ok = (stat(cpath, &st) == 0) ? 1 : 0;
  }
  free(cpath);
  return ok;
#endif
}

MOONBIT_FFI_EXPORT int32_t mbt_posix_is_dir(moonbit_string_t path) {
#ifdef _WIN32
  (void)path;
  return 0;
#else
  char *cpath = mbt_posix_str_to_utf8(path);
  if (cpath == NULL) return 0;
  int ok = 0;
  {
    MBT_POSIX_GIL_RELEASE_SCOPE;
    struct stat st;
    ok = (stat(cpath, &st) == 0 && S_ISDIR(st.st_mode)) ? 1 : 0;
  }
  free(cpath);
  return ok;
#endif
}

MOONBIT_FFI_EXPORT int32_t mbt_posix_mkdir_p(moonbit_string_t path) {
#ifdef _WIN32
  (void)path;
  return ENOSYS;
#else
  char *cpath = mbt_posix_str_to_utf8(path);
  if (cpath == NULL) {
    return mbt_posix_tls_errno != 0 ? mbt_posix_tls_errno : EINVAL;
  }
  size_t n = strlen(cpath);
  if (n == 0) {
    free(cpath);
    return ENOENT;
  }
  while (n > 1 && cpath[n - 1] == '/') {
    cpath[--n] = '\0';
  }
  int32_t err = 0;
  {
    MBT_POSIX_GIL_RELEASE_SCOPE;
    for (size_t i = 1; i <= n; i++) {
      if (cpath[i] == '/' || cpath[i] == '\0') {
        char saved = cpath[i];
        cpath[i] = '\0';
        if (mkdir(cpath, 0755) != 0) {
          int e = errno;
          if (e == EEXIST) {
            struct stat st;
            if (stat(cpath, &st) != 0 || !S_ISDIR(st.st_mode)) {
              err = ENOTDIR;
              break;
            }
          } else {
            err = e != 0 ? e : EIO;
            break;
          }
        }
        cpath[i] = saved;
      }
    }
  }
  free(cpath);
  return err;
#endif
}

MOONBIT_FFI_EXPORT int32_t mbt_posix_remove_file(moonbit_string_t path) {
#ifdef _WIN32
  (void)path;
  return ENOSYS;
#else
  char *cpath = mbt_posix_str_to_utf8(path);
  if (cpath == NULL) {
    return mbt_posix_tls_errno != 0 ? mbt_posix_tls_errno : EINVAL;
  }
  int rc = 0;
  int saved = 0;
  {
    MBT_POSIX_GIL_RELEASE_SCOPE;
    rc = unlink(cpath);
    saved = errno;
  }
  free(cpath);
  return rc == 0 ? 0 : (saved != 0 ? saved : EIO);
#endif
}

static void mbt_posix_noop_finalize(void *ptr) {
  (void)ptr;
}

MOONBIT_FFI_EXPORT void *mbt_posix_dir_open(moonbit_string_t path) {
  mbt_posix_tls_errno = 0;
#ifdef _WIN32
  (void)path;
  mbt_posix_tls_errno = ENOSYS;
  return moonbit_make_external_object(mbt_posix_noop_finalize, sizeof(void *));
#else
  char *cpath = mbt_posix_str_to_utf8(path);
  DIR *d = NULL;
  int saved = 0;
  if (cpath != NULL) {
    {
      MBT_POSIX_GIL_RELEASE_SCOPE;
      d = opendir(cpath);
      saved = errno;
    }
    free(cpath);
    if (d == NULL) {
      mbt_posix_tls_errno = saved != 0 ? saved : EIO;
    }
  }
  mbt_posix_dir_box_t *box = (mbt_posix_dir_box_t *)moonbit_make_external_object(
      mbt_posix_dir_finalize, sizeof(mbt_posix_dir_box_t));
  pthread_mutex_init(&box->mu, NULL);
  box->dir = d;
  return box;
#endif
}

MOONBIT_FFI_EXPORT int32_t mbt_posix_dir_is_open(void *box) {
#ifdef _WIN32
  (void)box;
  return 0;
#else
  mbt_posix_dir_box_t *b = (mbt_posix_dir_box_t *)box;
  if (b == NULL) return 0;
  int32_t open_flag = 0;
  {
    MBT_POSIX_GIL_RELEASE_SCOPE;
    pthread_mutex_lock(&b->mu);
    open_flag = (b->dir != NULL) ? 1 : 0;
    pthread_mutex_unlock(&b->mu);
  }
  return open_flag;
#endif
}

MOONBIT_FFI_EXPORT moonbit_string_t mbt_posix_dir_next(void *box) {
  mbt_posix_tls_errno = 0;
#ifdef _WIN32
  (void)box;
  mbt_posix_tls_errno = ENOSYS;
  return moonbit_make_string_raw(0);
#else
  mbt_posix_dir_box_t *b = (mbt_posix_dir_box_t *)box;
  if (b == NULL) {
    mbt_posix_tls_errno = EBADF;
    return moonbit_make_string_raw(0);
  }
  char stack_name[512];
  char *heap_name = NULL;
  const char *found = NULL;
  int saved_errno = 0;
  int is_ebadf = 0;
  {
    MBT_POSIX_GIL_RELEASE_SCOPE;
    pthread_mutex_lock(&b->mu);
    if (b->dir == NULL) {
      is_ebadf = 1;
    } else {
      while (1) {
        errno = 0;
        struct dirent *ent = readdir(b->dir);
        if (ent == NULL) {
          saved_errno = errno;
          break;
        }
        if (strcmp(ent->d_name, ".") == 0 || strcmp(ent->d_name, "..") == 0) {
          continue;
        }
        size_t nlen = strlen(ent->d_name);
        if (nlen < sizeof(stack_name)) {
          memcpy(stack_name, ent->d_name, nlen + 1);
          found = stack_name;
        } else {
          heap_name = (char *)malloc(nlen + 1);
          if (heap_name != NULL) {
            memcpy(heap_name, ent->d_name, nlen + 1);
            found = heap_name;
          } else {
            saved_errno = ENOMEM;
          }
        }
        break;
      }
    }
    pthread_mutex_unlock(&b->mu);
  }
  if (is_ebadf) {
    mbt_posix_tls_errno = EBADF;
    return moonbit_make_string_raw(0);
  }
  if (found == NULL) {
    mbt_posix_tls_errno = saved_errno;
    return moonbit_make_string_raw(0);
  }
  moonbit_string_t out = mbt_posix_utf8_to_str(found);
  free(heap_name);
  return out;
#endif
}

MOONBIT_FFI_EXPORT void mbt_posix_dir_close(void *box) {
#ifdef _WIN32
  (void)box;
#else
  mbt_posix_dir_box_t *b = (mbt_posix_dir_box_t *)box;
  if (b == NULL) return;
  {
    MBT_POSIX_GIL_RELEASE_SCOPE;
    pthread_mutex_lock(&b->mu);
    if (b->dir != NULL) {
      closedir(b->dir);
      b->dir = NULL;
    }
    pthread_mutex_unlock(&b->mu);
  }
#endif
}

/* --- Sockets (IPv4 & Unix domain) --------------------------------------- */

MOONBIT_FFI_EXPORT void *mbt_posix_socket_connect_ipv4(moonbit_string_t host,
                                                       int32_t port) {
  mbt_posix_tls_errno = 0;
#ifdef _WIN32
  (void)host;
  (void)port;
  mbt_posix_tls_errno = ENOSYS;
  return mbt_posix_make_fd_box(-1);
#else
  if (port < 1 || port > 65535) {
    mbt_posix_tls_errno = EINVAL;
    return mbt_posix_make_fd_box(-1);
  }
  char *chost = mbt_posix_str_to_utf8(host);
  if (chost == NULL) {
    return mbt_posix_make_fd_box(-1);
  }
  int fd = -1;
  int err = 0;
  {
    MBT_POSIX_GIL_RELEASE_SCOPE;
    struct sockaddr_in sin;
    memset(&sin, 0, sizeof(sin));
    sin.sin_family = AF_INET;
    sin.sin_port = htons((uint16_t)port);
    if (inet_pton(AF_INET, chost, &sin.sin_addr) == 1) {
      fd = mbt_posix_socket_cloexec(AF_INET, SOCK_STREAM, 0);
      if (fd < 0) {
        err = errno != 0 ? errno : EIO;
      } else {
#ifdef SO_NOSIGPIPE
        int one = 1;
        (void)setsockopt(fd, SOL_SOCKET, SO_NOSIGPIPE, &one, sizeof(one));
#endif
        while (connect(fd, (struct sockaddr *)&sin, sizeof(sin)) != 0) {
          if (errno == EINTR) continue;
          err = errno != 0 ? errno : ECONNREFUSED;
          close(fd);
          fd = -1;
          break;
        }
      }
    } else {
      char port_buf[16];
      snprintf(port_buf, sizeof(port_buf), "%d", (int)port);
      struct addrinfo hints;
      memset(&hints, 0, sizeof(hints));
      hints.ai_family = AF_INET;
      hints.ai_socktype = SOCK_STREAM;
      struct addrinfo *res = NULL;
      int gai = getaddrinfo(chost, port_buf, &hints, &res);
      if (gai != 0 || res == NULL) {
        err = (gai == EAI_SYSTEM && errno != 0) ? errno : EINVAL;
      } else {
        for (struct addrinfo *it = res; it != NULL; it = it->ai_next) {
          int s = mbt_posix_socket_cloexec(it->ai_family, it->ai_socktype,
                                           it->ai_protocol);
          if (s < 0) {
            err = errno != 0 ? errno : EIO;
            continue;
          }
#ifdef SO_NOSIGPIPE
          int one = 1;
          (void)setsockopt(s, SOL_SOCKET, SO_NOSIGPIPE, &one, sizeof(one));
#endif
          int rc;
          do {
            rc = connect(s, it->ai_addr, it->ai_addrlen);
          } while (rc != 0 && errno == EINTR);
          if (rc == 0) {
            fd = s;
            err = 0;
            break;
          }
          err = errno != 0 ? errno : ECONNREFUSED;
          close(s);
        }
        freeaddrinfo(res);
      }
    }
  }
  free(chost);
  if (fd < 0) {
    mbt_posix_tls_errno = err != 0 ? err : ECONNREFUSED;
  }
  return mbt_posix_make_fd_box(fd);
#endif
}

MOONBIT_FFI_EXPORT void *mbt_posix_socket_connect_unix(moonbit_string_t path) {
  mbt_posix_tls_errno = 0;
#ifdef _WIN32
  (void)path;
  mbt_posix_tls_errno = ENOSYS;
  return mbt_posix_make_fd_box(-1);
#else
  char *cpath = mbt_posix_str_to_utf8(path);
  if (cpath == NULL) {
    return mbt_posix_make_fd_box(-1);
  }
  struct sockaddr_un addr;
  memset(&addr, 0, sizeof(addr));
  addr.sun_family = AF_UNIX;
  size_t plen = strlen(cpath);
  if (plen == 0 || plen >= sizeof(addr.sun_path)) {
    free(cpath);
    mbt_posix_tls_errno = plen == 0 ? EINVAL : ENAMETOOLONG;
    return mbt_posix_make_fd_box(-1);
  }
  memcpy(addr.sun_path, cpath, plen + 1);
  free(cpath);

  int fd = -1;
  int err = 0;
  {
    MBT_POSIX_GIL_RELEASE_SCOPE;
    fd = mbt_posix_socket_cloexec(AF_UNIX, SOCK_STREAM, 0);
    if (fd < 0) {
      err = errno != 0 ? errno : EIO;
    } else {
#ifdef SO_NOSIGPIPE
      int one = 1;
      (void)setsockopt(fd, SOL_SOCKET, SO_NOSIGPIPE, &one, sizeof(one));
#endif
      int rc;
      do {
        rc = connect(fd, (struct sockaddr *)&addr, sizeof(addr));
      } while (rc != 0 && errno == EINTR);
      if (rc != 0) {
        err = errno != 0 ? errno : ECONNREFUSED;
        close(fd);
        fd = -1;
      }
    }
  }
  if (fd < 0) {
    mbt_posix_tls_errno = err != 0 ? err : ECONNREFUSED;
  }
  return mbt_posix_make_fd_box(fd);
#endif
}

MOONBIT_FFI_EXPORT int32_t mbt_posix_fd_read(
    void *box, void *buf, int32_t off, int32_t len) {
  mbt_posix_tls_errno = 0;
#ifdef _WIN32
  (void)box;
  (void)buf;
  (void)off;
  (void)len;
  mbt_posix_tls_errno = ENOSYS;
  return -1;
#else
  mbt_posix_fd_box_t *b = (mbt_posix_fd_box_t *)box;
  int fd = b != NULL ? atomic_load_explicit(&b->fd, memory_order_acquire) : -1;
  if (fd < 0) {
    mbt_posix_tls_errno = EBADF;
    return -1;
  }
  if (buf == NULL || off < 0 || len < 0 ||
      (size_t)off + (size_t)len > (size_t)Moonbit_array_length(buf)) {
    mbt_posix_tls_errno = EINVAL;
    return -1;
  }
  if (len == 0) {
    return 0;
  }
  uint8_t stack_buf[4096];
  uint8_t *heap_buf = NULL;
  uint8_t *dst = stack_buf;
  if ((size_t)len > sizeof(stack_buf)) {
    heap_buf = (uint8_t *)malloc((size_t)len);
    if (heap_buf == NULL) {
      mbt_posix_tls_errno = ENOMEM;
      return -1;
    }
    dst = heap_buf;
  }
  ssize_t n = -1;
  int err = 0;
  {
    MBT_POSIX_GIL_RELEASE_SCOPE;
    while (1) {
      n = read(fd, dst, (size_t)len);
      if (n < 0) {
        if (errno == EINTR) continue;
        err = errno != 0 ? errno : EIO;
        break;
      }
      break;
    }
  }
  if (n < 0) {
    free(heap_buf);
    mbt_posix_tls_errno = err;
    return -1;
  }
  if (n > 0) {
    memcpy((uint8_t *)buf + off, dst, (size_t)n);
  }
  free(heap_buf);
  return (int32_t)n;
#endif
}

MOONBIT_FFI_EXPORT int32_t mbt_posix_socket_write_all(
    void *box, moonbit_bytes_t data, int32_t off, int32_t len) {
#ifdef _WIN32
  (void)box;
  (void)data;
  (void)off;
  (void)len;
  return ENOSYS;
#else
  mbt_posix_fd_box_t *b = (mbt_posix_fd_box_t *)box;
  int fd = b != NULL ? atomic_load_explicit(&b->fd, memory_order_acquire) : -1;
  if (fd < 0) {
    return EBADF;
  }
  if (data == NULL || off < 0 || len < 0 ||
      (size_t)off + (size_t)len > (size_t)Moonbit_array_length(data)) {
    return EINVAL;
  }
  if (len == 0) {
    return 0;
  }
  uint8_t stack_buf[4096];
  uint8_t *heap_buf = NULL;
  const uint8_t *src = stack_buf;
  if ((size_t)len <= sizeof(stack_buf)) {
    memcpy(stack_buf, (const uint8_t *)data + off, (size_t)len);
  } else {
    heap_buf = (uint8_t *)malloc((size_t)len);
    if (heap_buf == NULL) {
      return ENOMEM;
    }
    memcpy(heap_buf, (const uint8_t *)data + off, (size_t)len);
    src = heap_buf;
  }
  int32_t err = 0;
  {
    MBT_POSIX_GIL_RELEASE_SCOPE;
    err = send_full_sock(fd, src, (size_t)len);
  }
  free(heap_buf);
  return err;
#endif
}

/* --- PTY master --------------------------------------------------------- */

MOONBIT_FFI_EXPORT void *mbt_posix_pty_open(void) {
  mbt_posix_tls_errno = 0;
#ifdef _WIN32
  mbt_posix_tls_errno = ENOSYS;
  return mbt_posix_make_fd_box(-1);
#else
  int fd = -1;
  int err = 0;
  {
    MBT_POSIX_GIL_RELEASE_SCOPE;
    fd = posix_openpt(O_RDWR | O_NOCTTY);
    if (fd < 0) {
      err = errno != 0 ? errno : EIO;
    } else {
      set_cloexec(fd);
      if (grantpt(fd) != 0 || unlockpt(fd) != 0) {
        err = errno != 0 ? errno : EIO;
        close(fd);
        fd = -1;
      }
    }
  }
  if (fd < 0) {
    mbt_posix_tls_errno = err != 0 ? err : EIO;
  }
  return mbt_posix_make_fd_box(fd);
#endif
}

MOONBIT_FFI_EXPORT moonbit_string_t mbt_posix_pty_pts_name(void *box) {
#ifdef _WIN32
  (void)box;
  return moonbit_make_string_raw(0);
#else
  mbt_posix_fd_box_t *b = (mbt_posix_fd_box_t *)box;
  int fd = b != NULL ? atomic_load_explicit(&b->fd, memory_order_acquire) : -1;
  if (fd < 0) {
    return moonbit_make_string_raw(0);
  }
  char buf[256];
  memset(buf, 0, sizeof(buf));
  if (ptsname_r(fd, buf, sizeof(buf)) != 0) {
    return moonbit_make_string_raw(0);
  }
  buf[sizeof(buf) - 1] = '\0';
  return mbt_posix_utf8_to_str(buf);
#endif
}

MOONBIT_FFI_EXPORT int32_t mbt_posix_pty_write(
    void *box, moonbit_bytes_t data, int32_t off, int32_t len) {
  mbt_posix_tls_errno = 0;
#ifdef _WIN32
  (void)box;
  (void)data;
  (void)off;
  (void)len;
  mbt_posix_tls_errno = ENOSYS;
  return -1;
#else
  mbt_posix_fd_box_t *b = (mbt_posix_fd_box_t *)box;
  int fd = b != NULL ? atomic_load_explicit(&b->fd, memory_order_acquire) : -1;
  if (fd < 0) {
    mbt_posix_tls_errno = EBADF;
    return -1;
  }
  if (data == NULL || off < 0 || len < 0 ||
      (size_t)off + (size_t)len > (size_t)Moonbit_array_length(data)) {
    mbt_posix_tls_errno = EINVAL;
    return -1;
  }
  if (len == 0) {
    return 0;
  }
  uint8_t stack_buf[4096];
  uint8_t *heap_buf = NULL;
  const uint8_t *src = stack_buf;
  if ((size_t)len <= sizeof(stack_buf)) {
    memcpy(stack_buf, (const uint8_t *)data + off, (size_t)len);
  } else {
    heap_buf = (uint8_t *)malloc((size_t)len);
    if (heap_buf == NULL) {
      mbt_posix_tls_errno = ENOMEM;
      return -1;
    }
    memcpy(heap_buf, (const uint8_t *)data + off, (size_t)len);
    src = heap_buf;
  }
  ssize_t n = -1;
  int err = 0;
  {
    MBT_POSIX_GIL_RELEASE_SCOPE;
    while (1) {
      n = write(fd, src, (size_t)len);
      if (n < 0) {
        if (errno == EINTR) continue;
        err = errno != 0 ? errno : EIO;
        break;
      }
      break;
    }
  }
  free(heap_buf);
  if (n < 0) {
    mbt_posix_tls_errno = err;
    return -1;
  }
  return (int32_t)n;
#endif
}

MOONBIT_FFI_EXPORT int32_t mbt_posix_pty_set_winsize(
    void *box, int32_t cols, int32_t rows) {
#ifdef _WIN32
  (void)box;
  (void)cols;
  (void)rows;
  return ENOSYS;
#else
  mbt_posix_fd_box_t *b = (mbt_posix_fd_box_t *)box;
  int fd = b != NULL ? atomic_load_explicit(&b->fd, memory_order_acquire) : -1;
  if (fd < 0) {
    return EBADF;
  }
  if (cols < 0 || cols > 65535 || rows < 0 || rows > 65535) {
    return EINVAL;
  }
  struct winsize ws;
  memset(&ws, 0, sizeof(ws));
  ws.ws_col = (unsigned short)cols;
  ws.ws_row = (unsigned short)rows;
  if (ioctl(fd, TIOCSWINSZ, &ws) != 0) {
    return errno != 0 ? errno : EIO;
  }
  return 0;
#endif
}

/* --- Internal loopback test helpers (used only by posix_wbtest.mbt) ----- */

MOONBIT_FFI_EXPORT int32_t mbt_posix_test_listen_ipv4(void) {
#ifdef _WIN32
  return -1;
#else
  int s = mbt_posix_socket_cloexec(AF_INET, SOCK_STREAM, 0);
  if (s < 0) return -1;
  int one = 1;
  (void)setsockopt(s, SOL_SOCKET, SO_REUSEADDR, &one, sizeof(one));
  struct sockaddr_in sin;
  memset(&sin, 0, sizeof(sin));
  sin.sin_family = AF_INET;
  (void)inet_pton(AF_INET, "127.0.0.1", &sin.sin_addr);
  sin.sin_port = 0;
  if (bind(s, (struct sockaddr *)&sin, sizeof(sin)) != 0 || listen(s, 4) != 0) {
    close(s);
    return -1;
  }
  return (int32_t)s;
#endif
}

MOONBIT_FFI_EXPORT int32_t mbt_posix_test_sock_port(int32_t s) {
#ifdef _WIN32
  (void)s;
  return -1;
#else
  struct sockaddr_in sin;
  socklen_t len = sizeof(sin);
  memset(&sin, 0, sizeof(sin));
  if (getsockname((int)s, (struct sockaddr *)&sin, &len) != 0) return -1;
  return (int32_t)ntohs(sin.sin_port);
#endif
}

MOONBIT_FFI_EXPORT int32_t mbt_posix_test_listen_unix(moonbit_string_t path) {
#ifdef _WIN32
  (void)path;
  return -1;
#else
  char *cpath = mbt_posix_str_to_utf8(path);
  if (cpath == NULL) return -1;
  struct sockaddr_un addr;
  memset(&addr, 0, sizeof(addr));
  addr.sun_family = AF_UNIX;
  size_t plen = strlen(cpath);
  if (plen == 0 || plen >= sizeof(addr.sun_path)) {
    free(cpath);
    return -1;
  }
  unlink(cpath);
  memcpy(addr.sun_path, cpath, plen + 1);
  free(cpath);
  int s = mbt_posix_socket_cloexec(AF_UNIX, SOCK_STREAM, 0);
  if (s < 0) return -1;
  if (bind(s, (struct sockaddr *)&addr, sizeof(addr)) != 0 || listen(s, 4) != 0) {
    close(s);
    return -1;
  }
  return (int32_t)s;
#endif
}

#ifndef _WIN32
typedef struct {
  int listen_fd;
  uint8_t reply[64];
  int32_t reply_len;
} mbt_posix_test_srv_t;

static void *mbt_posix_test_srv_thread(void *arg) {
  mbt_posix_test_srv_t *s = (mbt_posix_test_srv_t *)arg;
  int c = accept(s->listen_fd, NULL, NULL);
  if (c >= 0) {
    char req[256];
    ssize_t nr = read(c, req, sizeof(req));
    if (nr > 0) {
      if (s->reply_len > 0) {
        (void)write_full_fd(c, s->reply, (size_t)s->reply_len);
      } else {
        (void)write_full_fd(c, (const uint8_t *)req, (size_t)nr);
      }
    }
    close(c);
  }
  close(s->listen_fd);
  free(s);
  return NULL;
}
#endif

MOONBIT_FFI_EXPORT int32_t mbt_posix_test_serve_once_bg(
    int32_t listen_fd, moonbit_bytes_t reply, int32_t len) {
#ifdef _WIN32
  (void)listen_fd;
  (void)reply;
  (void)len;
  return -1;
#else
  if (listen_fd < 0 || len < 0 || len > 64) return -1;
  if (len > 0 && (reply == NULL || len > (int32_t)Moonbit_array_length(reply))) {
    return -1;
  }
  mbt_posix_test_srv_t *arg = (mbt_posix_test_srv_t *)malloc(sizeof(*arg));
  if (arg == NULL) return -1;
  arg->listen_fd = (int)listen_fd;
  arg->reply_len = len;
  if (reply != NULL && len > 0) {
    memcpy(arg->reply, reply, (size_t)len);
  }
  pthread_t th;
  if (pthread_create(&th, NULL, mbt_posix_test_srv_thread, arg) != 0) {
    free(arg);
    return -1;
  }
  pthread_detach(th);
  return 0;
#endif
}

MOONBIT_FFI_EXPORT void mbt_posix_test_close_raw(int32_t fd) {
#ifndef _WIN32
  if (fd >= 0) close((int)fd);
#else
  (void)fd;
#endif
}

MOONBIT_FFI_EXPORT int32_t mbt_posix_test_pty_slave_open(moonbit_string_t path) {
#ifdef _WIN32
  (void)path;
  return -1;
#else
  char *cpath = mbt_posix_str_to_utf8(path);
  if (cpath == NULL) return -1;
  int fd = open(cpath, O_RDWR | O_NOCTTY | O_CLOEXEC);
  free(cpath);
  if (fd >= 0) {
    struct termios tio;
    if (tcgetattr(fd, &tio) == 0) {
      tio.c_lflag &= (tcflag_t)~(ECHO | ICANON);
      (void)tcsetattr(fd, TCSANOW, &tio);
    }
  }
  return (int32_t)fd;
#endif
}

MOONBIT_FFI_EXPORT int32_t mbt_posix_test_raw_write(int32_t fd,
                                                    moonbit_bytes_t data,
                                                    int32_t len) {
#ifdef _WIN32
  (void)fd;
  (void)data;
  (void)len;
  return -1;
#else
  if (fd < 0 || data == NULL || len < 0 ||
      len > (int32_t)Moonbit_array_length(data)) {
    return -1;
  }
  if (len == 0) return 0;
  uint8_t stack_buf[4096];
  uint8_t *heap_buf = NULL;
  const uint8_t *src = stack_buf;
  if ((size_t)len <= sizeof(stack_buf)) {
    memcpy(stack_buf, (const uint8_t *)data, (size_t)len);
  } else {
    heap_buf = (uint8_t *)malloc((size_t)len);
    if (heap_buf == NULL) return -1;
    memcpy(heap_buf, (const uint8_t *)data, (size_t)len);
    src = heap_buf;
  }
  ssize_t n = -1;
  {
    MBT_POSIX_GIL_RELEASE_SCOPE;
    n = write_full_fd((int)fd, src, (size_t)len);
  }
  free(heap_buf);
  return (int32_t)n;
#endif
}

MOONBIT_FFI_EXPORT int32_t mbt_posix_test_raw_read(int32_t fd, void *buf,
                                                   int32_t len) {
#ifdef _WIN32
  (void)fd;
  (void)buf;
  (void)len;
  return -1;
#else
  if (fd < 0 || buf == NULL || len <= 0 ||
      len > (int32_t)Moonbit_array_length(buf)) {
    return -1;
  }
  uint8_t stack_buf[4096];
  uint8_t *heap_buf = NULL;
  uint8_t *dst = stack_buf;
  if ((size_t)len > sizeof(stack_buf)) {
    heap_buf = (uint8_t *)malloc((size_t)len);
    if (heap_buf == NULL) return -1;
    dst = heap_buf;
  }
  ssize_t n = -1;
  {
    MBT_POSIX_GIL_RELEASE_SCOPE;
    while (1) {
      n = read((int)fd, dst, (size_t)len);
      if (n < 0 && errno == EINTR) continue;
      break;
    }
  }
  if (n > 0) {
    memcpy(buf, dst, (size_t)n);
  }
  free(heap_buf);
  return (int32_t)n;
#endif
}
