/*
 * Headerless GStreamer video frame & info helpers (LNX-08).
 */
#include <limits.h>
#include <moonbit.h>
#include <stddef.h>
#include <stdint.h>
#include <string.h>

int32_t linux_gil_release(void);
int32_t linux_gil_leaf_release(void);
void linux_gil_restore_ptr(int32_t *token);
#define LINUX_GIL_RELEASE_SCOPE                                                \
  int32_t linux_gil_tok_ __attribute__((cleanup(linux_gil_restore_ptr),        \
                                        unused)) = linux_gil_release()
#define LINUX_GIL_LEAF_SCOPE                                                   \
  int32_t linux_gil_tok_ __attribute__((cleanup(linux_gil_restore_ptr),        \
                                        unused)) = linux_gil_leaf_release()

void *linux_unwrap_boxed(void *wrapped);
moonbit_bytes_t linux_null_bytes(void);

int32_t gst_video_frame_map(void *frame, const void *info, void *buffer,
                            int32_t flags);
void gst_video_frame_unmap(void *frame);
size_t gst_buffer_get_size(void *buffer);
size_t gst_buffer_extract(void *buffer, size_t offset, void *dest, size_t size);

MOONBIT_FFI_EXPORT void mbt_gst_video_info_metrics(void *info_h,
                                                   int32_t *out6) {
  const unsigned char *info = (const unsigned char *)linux_unwrap_boxed(info_h);
  if (info == NULL || out6 == NULL || Moonbit_array_length(out6) < 6) {
    return;
  }
  const int32_t *finfo = *(const int32_t *const *)(info + 0);
  out6[0] = finfo != NULL ? finfo[0] : 0;
  out6[1] = *(const int32_t *)(info + 16);
  out6[2] = *(const int32_t *)(info + 20);
  out6[3] = *(const int32_t *)(info + 104);
  out6[4] = *(const int32_t *)(info + 108);
  out6[5] = *(const int32_t *)(info + 112);
}

MOONBIT_FFI_EXPORT moonbit_bytes_t mbt_gst_video_frame_map_read(
    void *buf_h, void *info_h, int32_t *out_meta) {
  int has_meta = (out_meta != NULL && Moonbit_array_length(out_meta) >= 7);
  if (has_meta) {
    memset(out_meta, 0, sizeof(int32_t) * 7);
  }
  void *buf = linux_unwrap_boxed(buf_h);
  const unsigned char *info = (const unsigned char *)linux_unwrap_boxed(info_h);
  if (buf == NULL || info == NULL) {
    return linux_null_bytes();
  }
  /* GstVideoFrame: sizeof=664; GST_MAP_READ=1 */
  _Alignas(16) unsigned char frame[664];
  memset(frame, 0, sizeof(frame));
  int32_t ok = 0;
  {
    LINUX_GIL_RELEASE_SCOPE;
    ok = gst_video_frame_map(frame, info, buf, 1);
  }
  if (!ok) {
    return linux_null_bytes();
  }
  const int32_t *finfo = *(const int32_t *const *)(frame + 0);
  int32_t fmt = finfo != NULL ? finfo[0] : 0;
  int32_t width = *(const int32_t *)(frame + 16);
  int32_t height = *(const int32_t *)(frame + 20);
  int32_t s0 = *(const int32_t *)(frame + 104);
  int32_t s1 = *(const int32_t *)(frame + 108);
  int32_t s2 = *(const int32_t *)(frame + 112);
  size_t total = gst_buffer_get_size(buf);
  if (total > (size_t)INT32_MAX) {
    {
      LINUX_GIL_RELEASE_SCOPE;
      gst_video_frame_unmap(frame);
    }
    return moonbit_make_bytes_raw(0);
  }
  moonbit_bytes_t out = moonbit_make_bytes_raw((int32_t)total);
  if (total > 0) {
    size_t copied = 0;
    {
      LINUX_GIL_LEAF_SCOPE;
      copied = gst_buffer_extract(buf, 0, out, total);
    }
    if (copied < total) {
      memset(out + copied, 0, total - copied);
    }
  }
  {
    LINUX_GIL_RELEASE_SCOPE;
    gst_video_frame_unmap(frame);
  }
  if (has_meta) {
    out_meta[0] = 1;
    out_meta[1] = fmt;
    out_meta[2] = width;
    out_meta[3] = height;
    out_meta[4] = s0;
    out_meta[5] = s1;
    out_meta[6] = s2;
  }
  return out;
}
