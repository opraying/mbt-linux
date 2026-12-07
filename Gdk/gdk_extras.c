/*
 * Headerless Gdk4 extra shims for GIR-omitted methods:
 * - gdk_dmabuf_texture_builder_build (destroy callback)
 * - gdk_clipboard_set_text / gdk_clipboard_set_texture (introspectable="0")
 * - gdk_clipboard_read_async / gdk_clipboard_read_finish (out_mime_type)
 */
#include <moonbit.h>
#include <stddef.h>
#include <stdint.h>
#include <stdlib.h>

#include "../LinuxRuntime/runtime.h"

void *gdk_dmabuf_texture_builder_build(void *builder, void *destroy, void *data,
                                      void **err);
void gdk_clipboard_set_text(void *clipboard, const char *text);
void gdk_clipboard_set_texture(void *clipboard, void *texture);
void gdk_clipboard_read_async(void *clipboard, const char **mime_types,
                              int32_t io_priority, void *cancellable,
                              void *callback, void *user_data);
void *gdk_clipboard_read_finish(void *clipboard, void *result,
                                const char **out_mime_type, void **err);

MOONBIT_FFI_EXPORT void *mbt_gdk_dmabuf_texture_builder_build(void *b_h) {
  void *b = linux_unwrap_gobject(b_h);
  if (b == NULL) {
    return NULL;
  }
  void *err = NULL;
  void *tex = NULL;
  {
    LINUX_GIL_RELEASE_SCOPE;
    tex = gdk_dmabuf_texture_builder_build(b, NULL, NULL, &err);
  }
  if (err != NULL) {
    linux_stash_gerror(err);
  }
  return linux_wrap_gobject_full(tex);
}

MOONBIT_FFI_EXPORT void mbt_gdk_clipboard_set_text(void *cb_h,
                                                   moonbit_string_t text) {
  void *cb = linux_unwrap_gobject(cb_h);
  if (cb == NULL) {
    return;
  }
  LINUX_STR_TMP(u, text);
  if (u != NULL) {
    LINUX_GIL_RELEASE_SCOPE;
    gdk_clipboard_set_text(cb, u);
  }
}

MOONBIT_FFI_EXPORT void mbt_gdk_clipboard_set_texture(void *cb_h, void *tex_h) {
  void *cb = linux_unwrap_gobject(cb_h);
  void *tex = linux_unwrap_gobject(tex_h);
  if (cb != NULL) {
    LINUX_GIL_RELEASE_SCOPE;
    gdk_clipboard_set_texture(cb, tex);
  }
}

typedef void (*mbt_gdk_ready_cb_t)(void *source_object, void *res,
                                   void *user_data);

MOONBIT_FFI_EXPORT int32_t mbt_gdk_clipboard_read_start(
    void *cb_h, void *mimes_arr, int32_t io_priority, void *cancel_h,
    uint64_t cb_addr, uint64_t user_data) {
  void *cb = linux_unwrap_gobject(cb_h);
  if (cb == NULL) {
    if (cb_addr != 0) {
      ((mbt_gdk_ready_cb_t)(uintptr_t)cb_addr)(NULL, NULL,
                                               (void *)(uintptr_t)user_data);
    }
    return 0;
  }
  void *cancel = linux_unwrap_gobject(cancel_h);
  char **mimes = linux_strv_from_mbt(mimes_arr);
  {
    LINUX_GIL_RELEASE_SCOPE;
    gdk_clipboard_read_async(cb, (const char **)mimes, io_priority, cancel,
                             (void *)(uintptr_t)cb_addr,
                             (void *)(uintptr_t)user_data);
  }
  linux_strv_free_temp(mimes);
  return 1;
}

MOONBIT_FFI_EXPORT void *mbt_gdk_clipboard_read_finish(void *cb_h, void *res_h,
                                                       uint64_t *out_mime_raw) {
  int has_out = (out_mime_raw != NULL && Moonbit_array_length(out_mime_raw) >= 1);
  if (has_out) {
    out_mime_raw[0] = 0;
  }
  void *cb = linux_unwrap_gobject(cb_h);
  void *res = linux_unwrap_gobject(res_h);
  if (cb == NULL || res == NULL) {
    return NULL;
  }
  const char *mime = NULL;
  void *err = NULL;
  void *stream = NULL;
  {
    LINUX_GIL_RELEASE_SCOPE;
    stream = gdk_clipboard_read_finish(cb, res, &mime, &err);
  }
  if (has_out) {
    out_mime_raw[0] = (uint64_t)(uintptr_t)mime;
  }
  if (err != NULL) {
    linux_stash_gerror(err);
  }
  return linux_wrap_gobject_full(stream);
}
