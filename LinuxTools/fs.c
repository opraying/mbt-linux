/*
 * Tiny POSIX helpers for LinuxTools: files, directories, symlinks, a clock, and
 * the UTF-8 <-> MoonBit String conversions the XML reader needs. Everything
 * else (XML, GIR, TOML, emit) is MoonBit.
 */
#include <moonbit.h>

#include <dirent.h>
#include <errno.h>
#include <limits.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include <time.h>
#include <unistd.h>

/* UTF-16 String -> malloc'ed NUL-terminated UTF-8. */
static char *gtools_utf8(moonbit_string_t s, size_t *len) {
  int32_t n = (int32_t)Moonbit_array_length(s);
  char *out = (char *)malloc((size_t)n * 3 + 1);
  if (out == NULL) {
    if (len != NULL) {
      *len = 0;
    }
    return NULL;
  }
  size_t o = 0;
  for (int32_t i = 0; i < n; i++) {
    uint32_t c = s[i];
    if (c >= 0xD800 && c <= 0xDBFF && i + 1 < n && s[i + 1] >= 0xDC00 &&
        s[i + 1] <= 0xDFFF) {
      c = 0x10000 + ((c - 0xD800) << 10) + (uint32_t)(s[i + 1] - 0xDC00);
      i += 1;
    } else if (c >= 0xD800 && c <= 0xDFFF) {
      c = 0xFFFD;
    }
    if (c < 0x80) {
      out[o++] = (char)c;
    } else if (c < 0x800) {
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

/* Decode UTF-8 `p[0..len)` into a MoonBit String. When `unescape` is set,
 * XML entities (&lt; &gt; &amp; &quot; &apos; &#N; &#xH;) are decoded too. */
static moonbit_string_t gtools_decode(const unsigned char *p, size_t len,
                                      int unescape) {
  uint16_t *tmp = (uint16_t *)malloc((len + 1) * sizeof(uint16_t) * 2);
  if (tmp == NULL) {
    return moonbit_make_string_raw(0);
  }
  size_t o = 0;
  for (size_t i = 0; i < len;) {
    uint32_t cp;
    unsigned char b = p[i];
    if (unescape && b == '&') {
      size_t j = i + 1;
      while (j < len && p[j] != ';' && j - i < 12) {
        j++;
      }
      if (j < len && p[j] == ';') {
        size_t n = j - i - 1;
        const unsigned char *e = p + i + 1;
        uint32_t r = 0;
        int ok = 1;
        if (n == 2 && memcmp(e, "lt", 2) == 0) {
          r = '<';
        } else if (n == 2 && memcmp(e, "gt", 2) == 0) {
          r = '>';
        } else if (n == 3 && memcmp(e, "amp", 3) == 0) {
          r = '&';
        } else if (n == 4 && memcmp(e, "quot", 4) == 0) {
          r = '"';
        } else if (n == 4 && memcmp(e, "apos", 4) == 0) {
          r = '\'';
        } else if (n >= 2 && e[0] == '#') {
          int hex = e[1] == 'x' || e[1] == 'X';
          size_t k = hex ? 2 : 1;
          if (k >= n) {
            ok = 0;
          }
          for (; ok && k < n; k++) {
            unsigned char d = e[k];
            int v = d >= '0' && d <= '9'   ? d - '0'
                    : hex && d >= 'a' && d <= 'f' ? d - 'a' + 10
                    : hex && d >= 'A' && d <= 'F' ? d - 'A' + 10
                                                  : -1;
            if (v < 0) {
              ok = 0;
              break;
            }
            r = r * (hex ? 16 : 10) + (uint32_t)v;
          }
        } else {
          ok = 0;
        }
        if (ok) {
          cp = r;
          i = j + 1;
          goto emit;
        }
      }
    }
    if (b < 0x80) {
      cp = b;
      i += 1;
    } else {
      int need = b >= 0xF0 ? 3 : b >= 0xE0 ? 2 : b >= 0xC0 ? 1 : 0;
      cp = need == 3 ? (b & 0x07) : need == 2 ? (b & 0x0F) : need == 1 ? (b & 0x1F) : 0xFFFD;
      size_t k = 1;
      for (; (int)k <= need && i + k < len && (p[i + k] & 0xC0) == 0x80; k++) {
        cp = (cp << 6) | (p[i + k] & 0x3F);
      }
      if ((int)k <= need) {
        cp = 0xFFFD;
      }
      i += k;
    }
  emit:
    if (cp >= 0x10000) {
      cp -= 0x10000;
      tmp[o++] = (uint16_t)(0xD800 + (cp >> 10));
      tmp[o++] = (uint16_t)(0xDC00 + (cp & 0x3FF));
    } else {
      tmp[o++] = (uint16_t)cp;
    }
  }
  moonbit_string_t out = moonbit_make_string_raw((int32_t)o);
  memcpy(out, tmp, o * sizeof(uint16_t));
  free(tmp);
  return out;
}

MOONBIT_FFI_EXPORT int32_t gtools_file_exists(moonbit_string_t path) {
  char *p = gtools_utf8(path, NULL);
  if (p == NULL) {
    return 0;
  }
  struct stat st;
  int r = stat(p, &st) == 0;
  free(p);
  return r;
}

/* Whole file as raw bytes; empty Bytes when it cannot be read. */
MOONBIT_FFI_EXPORT moonbit_bytes_t gtools_read_bytes(moonbit_string_t path) {
  char *p = gtools_utf8(path, NULL);
  if (p == NULL) {
    return moonbit_make_bytes_raw(0);
  }
  FILE *f = fopen(p, "rb");
  free(p);
  if (f == NULL) {
    return moonbit_make_bytes_raw(0);
  }
  if (fseek(f, 0, SEEK_END) != 0) {
    fclose(f);
    return moonbit_make_bytes_raw(0);
  }
  long n = ftell(f);
  if (n < 0 || n > (long)INT32_MAX || fseek(f, 0, SEEK_SET) != 0) {
    fclose(f);
    return moonbit_make_bytes_raw(0);
  }
  moonbit_bytes_t out = moonbit_make_bytes_raw((int32_t)n);
  size_t got = n > 0 ? fread(out, 1, (size_t)n, f) : 0;
  fclose(f);
  if (got != (size_t)n) {
    moonbit_decref(out);
    return moonbit_make_bytes_raw(0);
  }
  return out;
}

MOONBIT_FFI_EXPORT moonbit_string_t gtools_slice_to_string(moonbit_bytes_t b,
                                                           int32_t start,
                                                           int32_t end,
                                                           int32_t unescape) {
  int32_t n = (int32_t)Moonbit_array_length(b);
  if (start < 0) start = 0;
  if (end > n) end = n;
  if (end <= start) {
    return moonbit_make_string_raw(0);
  }
  return gtools_decode((const unsigned char *)b + start, (size_t)(end - start),
                       unescape);
}

MOONBIT_FFI_EXPORT moonbit_string_t gtools_read_utf8_file(moonbit_string_t path) {
  moonbit_bytes_t b = gtools_read_bytes(path);
  moonbit_string_t out = gtools_decode(
      (const unsigned char *)b, (size_t)Moonbit_array_length(b), 0);
  moonbit_decref(b);
  return out;
}

MOONBIT_FFI_EXPORT int32_t gtools_write_utf8_file(moonbit_string_t path,
                                                  moonbit_string_t contents) {
  char *p = gtools_utf8(path, NULL);
  size_t n = 0;
  char *data = gtools_utf8(contents, &n);
  struct stat st;
  if (stat(p, &st) == 0 && S_ISREG(st.st_mode) && (size_t)st.st_size == n) {
    if (n == 0) {
      free(p);
      free(data);
      return 0;
    }
    FILE *in = fopen(p, "rb");
    if (in != NULL) {
      char *cur = (char *)malloc(n);
      if (cur != NULL) {
        size_t got = fread(cur, 1, n, in);
        fclose(in);
        int same = (got == n && memcmp(cur, data, n) == 0);
        free(cur);
        if (same) {
          free(p);
          free(data);
          return 0;
        }
      } else {
        fclose(in);
      }
    }
  }
  FILE *f = fopen(p, "wb");
  int rc = 1;
  if (f != NULL) {
    rc = (n == 0 || fwrite(data, 1, n, f) == n) ? 0 : 2;
    if (fclose(f) != 0) rc = 3;
  }
  free(p);
  free(data);
  return rc;
}

MOONBIT_FFI_EXPORT int32_t gtools_mkdir_p(moonbit_string_t path) {
  char *p = gtools_utf8(path, NULL);
  size_t n = strlen(p);
  for (size_t i = 1; i <= n; i++) {
    if (p[i] == '/' || p[i] == 0) {
      char c = p[i];
      p[i] = 0;
      if (mkdir(p, 0777) != 0 && errno != EEXIST) {
        free(p);
        return 1;
      }
      p[i] = c;
    }
  }
  free(p);
  return 0;
}

/* Create `link_path` -> `target_rel`; an existing correct link is kept. */
MOONBIT_FFI_EXPORT int32_t gtools_symlink(moonbit_string_t link_path,
                                          moonbit_string_t target_rel) {
  char *l = gtools_utf8(link_path, NULL);
  char *t = gtools_utf8(target_rel, NULL);
  char buf[4096];
  ssize_t n = readlink(l, buf, sizeof(buf) - 1);
  int rc = 0;
  if (n >= 0) {
    buf[n] = 0;
    if (strcmp(buf, t) != 0) {
      unlink(l);
      rc = symlink(t, l) == 0 ? 0 : 1;
    }
  } else {
    unlink(l);
    rc = symlink(t, l) == 0 ? 0 : 1;
  }
  free(l);
  free(t);
  return rc;
}

MOONBIT_FFI_EXPORT int32_t gtools_unlink(moonbit_string_t path) {
  char *p = gtools_utf8(path, NULL);
  int r = unlink(p);
  free(p);
  return r;
}

/* "size:mtime" or "" when missing. */
MOONBIT_FFI_EXPORT moonbit_string_t gtools_file_fingerprint(moonbit_string_t path) {
  char *p = gtools_utf8(path, NULL);
  struct stat st;
  char buf[96];
  buf[0] = 0;
  if (stat(p, &st) == 0) {
    snprintf(buf, sizeof(buf), "%lld:%lld", (long long)st.st_size,
             (long long)st.st_mtime);
  }
  free(p);
  return gtools_decode((const unsigned char *)buf, strlen(buf), 0);
}

/* Directory entries (no . / ..), newline separated, unsorted. */
MOONBIT_FFI_EXPORT moonbit_string_t gtools_list_dir(moonbit_string_t path) {
  char *p = gtools_utf8(path, NULL);
  DIR *d = opendir(p);
  free(p);
  size_t cap = 1024, len = 0;
  char *out = (char *)malloc(cap);
  out[0] = 0;
  if (d != NULL) {
    struct dirent *e;
    while ((e = readdir(d)) != NULL) {
      if (strcmp(e->d_name, ".") == 0 || strcmp(e->d_name, "..") == 0) continue;
      size_t k = strlen(e->d_name);
      while (len + k + 2 > cap) {
        cap *= 2;
        out = (char *)realloc(out, cap);
      }
      memcpy(out + len, e->d_name, k);
      len += k;
      out[len++] = '\n';
      out[len] = 0;
    }
    closedir(d);
  }
  moonbit_string_t s = gtools_decode((const unsigned char *)out, len, 0);
  free(out);
  return s;
}

MOONBIT_FFI_EXPORT int64_t gtools_now_us(void) {
  struct timespec ts;
  if (clock_gettime(CLOCK_MONOTONIC, &ts) != 0) return 0;
  return (int64_t)ts.tv_sec * 1000000LL + (int64_t)ts.tv_nsec / 1000LL;
}
