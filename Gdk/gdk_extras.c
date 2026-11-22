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

int32_t linux_gil_release(void);
void linux_gil_restore_ptr(int32_t *token);
#define LINUX_GIL_RELEASE_SCOPE                                                \
  int32_t linux_gil_tok_ __attribute__((cleanup(linux_gil_restore_ptr),        \
                                        unused)) = linux_gil_release()

void *linux_unwrap_gobject(void *wrapped);
void *linux_wrap_gobject_full(void *obj);
void *linux_null_gobject(void);
char *linux_string_to_utf8(moonbit_string_t s);
char **linux_strv_from_mbt(void *arr);
void linux_strv_free_temp(char **strv);
void linux_stash_gerror(void *gerror);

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
    return linux_null_gobject();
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
  char *u = linux_string_to_utf8(text);
  if (u != NULL) {
    LINUX_GIL_RELEASE_SCOPE;
    gdk_clipboard_set_text(cb, u);
  }
  free(u);
}

MOONBIT_FFI_EXPORT void mbt_gdk_clipboard_set_texture(void *cb_h, void *tex_h) {
  void *cb = linux_unwrap_gobject(cb_h);
  void *tex = linux_unwrap_gobject(tex_h);
  if (cb != NULL) {
    LINUX_GIL_RELEASE_SCOPE;
    gdk_clipboard_set_texture(cb, tex);
  }
}

MOONBIT_FFI_EXPORT void mbt_gdk_clipboard_read_start(
    void *cb_h, void *mimes_arr, int32_t io_priority, void *cancel_h,
    uint64_t cb_addr, uint64_t user_data) {
  void *cb = linux_unwrap_gobject(cb_h);
  void *cancel = linux_unwrap_gobject(cancel_h);
  char **mimes = linux_strv_from_mbt(mimes_arr);
  {
    LINUX_GIL_RELEASE_SCOPE;
    gdk_clipboard_read_async(cb, (const char **)mimes, io_priority, cancel,
                             (void *)(uintptr_t)cb_addr,
                             (void *)(uintptr_t)user_data);
  }
  linux_strv_free_temp(mimes);
}

MOONBIT_FFI_EXPORT void *mbt_gdk_clipboard_read_finish(void *cb_h, void *res_h,
                                                       uint64_t *out_mime_raw) {
  void *cb = linux_unwrap_gobject(cb_h);
  void *res = linux_unwrap_gobject(res_h);
  const char *mime = NULL;
  void *err = NULL;
  void *stream = NULL;
  {
    LINUX_GIL_RELEASE_SCOPE;
    stream = gdk_clipboard_read_finish(cb, res, &mime, &err);
  }
  if (out_mime_raw != NULL) {
    out_mime_raw[0] = (uint64_t)(uintptr_t)mime;
  }
  if (err != NULL) {
    linux_stash_gerror(err);
  }
  return linux_wrap_gobject_full(stream);
}
