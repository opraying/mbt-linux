/*
 * Thin headerless C shim for `gst_init(NULL, NULL)` and `gst_init_check(NULL, NULL, &err)`
 * whose `inout` argc/argv parameters are skipped by GIR generation.
 */
#include <moonbit.h>
#include <stddef.h>
#include <stdint.h>

int32_t linux_gil_release(void);
void linux_gil_restore_ptr(int32_t *token);
#define LINUX_GIL_RELEASE_SCOPE                                                \
  int32_t linux_gil_tok_ __attribute__((cleanup(linux_gil_restore_ptr),        \
                                        unused)) = linux_gil_release()

void linux_stash_gerror(void *gerror);
void gst_init(int *argc, char ***argv);
int gst_init_check(int *argc, char ***argv, void **err);

MOONBIT_FFI_EXPORT void mbt_gst_init_void(void) {
  LINUX_GIL_RELEASE_SCOPE;
  gst_init(NULL, NULL);
}

MOONBIT_FFI_EXPORT int32_t mbt_gst_init_check(void) {
  void *err = NULL;
  int ret;
  {
    LINUX_GIL_RELEASE_SCOPE;
    ret = gst_init_check(NULL, NULL, &err);
  }
  if (err != NULL) {
    linux_stash_gerror(err);
  }
  return ret ? 1 : 0;
}

void *linux_unwrap_boxed(void *wrapped);
moonbit_bytes_t linux_null_bytes(void);
int32_t gst_buffer_map(void *buffer, void *info, int32_t flags);
void gst_buffer_unmap(void *buffer, void *info);

MOONBIT_FFI_EXPORT moonbit_bytes_t mbt_gst_buffer_map_read(void *buf_h,
                                                           int32_t *out_ok) {
  if (out_ok != NULL) { *out_ok = 0; }
  void *buf = linux_unwrap_boxed(buf_h);
  if (buf == NULL) { return linux_null_bytes(); }
  /* GstMapInfo: sizeof=104, data@16, size@24, GST_MAP_READ=1 */
  _Alignas(16) unsigned char info[104];
  int32_t ok = 0;
  {
    LINUX_GIL_RELEASE_SCOPE;
    ok = gst_buffer_map(buf, info, 1);
  }
  if (!ok) {
    return linux_null_bytes();
  }
  const unsigned char *data = *(const unsigned char *const *)(info + 16);
  size_t sz = *(const size_t *)(info + 24);
  moonbit_bytes_t out = moonbit_make_bytes((int32_t)sz, 0);
  if (sz > 0 && data != NULL) {
    /* Copy bytes inline before unmap */
    for (size_t i = 0; i < sz; i++) {
      out[i] = data[i];
    }
  }
  {
    LINUX_GIL_RELEASE_SCOPE;
    gst_buffer_unmap(buf, info);
  }
  if (out_ok != NULL) { *out_ok = 1; }
  return out;
}
