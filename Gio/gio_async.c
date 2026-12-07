/*
 * C async shim bridging g_file_load_contents_async/_finish to
 * LinuxRuntime.GioAsyncBox. Headerless stable ABI matching Gio.generated.c.
 */
#include <moonbit.h>
#include <stddef.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>

#include "../LinuxRuntime/runtime.h"

void *linux_wrap_variant_addr(uint64_t addr, int32_t transfer_full);
void g_free(void *mem);

void g_file_load_contents_async(void *file, void *cancellable, void *callback,
                                void *user_data);
int g_file_load_contents_finish(void *file, void *res, char **contents,
                                size_t *length, char **etag_out, void **error);
void g_bus_get(int bus_type, void *cancellable, void *callback,
               void *user_data);
int64_t g_input_stream_read(void *stream, void *buffer, size_t count,
                            void *cancellable, void **error);
void g_dbus_connection_call_with_unix_fd_list(
    void *connection, const char *bus_name, const char *object_path,
    const char *interface_name, const char *method_name, void *parameters,
    const void *reply_type, int flags, int timeout_msec, void *fd_list,
    void *cancellable, void *callback, void *user_data);
void *g_dbus_connection_call_with_unix_fd_list_finish(void *connection,
                                                      void **out_fd_list,
                                                      void *res, void **error);

typedef void (*mbt_gio_ready_cb_t)(void *source_object, void *res,
                                   void *user_data);

MOONBIT_FFI_EXPORT void mbt_gio_bus_get_start(int32_t bus_type, void *cancel_h,
                                              uint64_t cb_addr,
                                              uint64_t user_data) {
  void *cancel = linux_unwrap_gobject(cancel_h);
  LINUX_GIL_RELEASE_SCOPE;
  g_bus_get(bus_type, cancel, (void *)(uintptr_t)cb_addr,
            (void *)(uintptr_t)user_data);
}

MOONBIT_FFI_EXPORT int32_t mbt_gio_file_load_contents_start(
    void *file_h, void *cancel_h, uint64_t cb_addr, uint64_t user_data) {
  void *file = linux_unwrap_gobject(file_h);
  if (file == NULL) {
    if (cb_addr != 0) {
      ((mbt_gio_ready_cb_t)(uintptr_t)cb_addr)(NULL, NULL,
                                               (void *)(uintptr_t)user_data);
    }
    return 0;
  }
  void *cancel = linux_unwrap_gobject(cancel_h);
  {
    LINUX_GIL_RELEASE_SCOPE;
    g_file_load_contents_async(file, cancel, (void *)(uintptr_t)cb_addr,
                               (void *)(uintptr_t)user_data);
  }
  return 1;
}

MOONBIT_FFI_EXPORT moonbit_bytes_t mbt_gio_file_load_contents_finish(
    void *file_h, void *res_h) {
  void *file = linux_unwrap_gobject(file_h);
  void *res = linux_unwrap_gobject(res_h);
  if (file == NULL || res == NULL) {
    return moonbit_make_bytes_raw(0);
  }
  char *contents = NULL;
  size_t length = 0;
  void *gerr = NULL;
  int ok;
  {
    LINUX_GIL_RELEASE_SCOPE;
    ok = g_file_load_contents_finish(file, res, &contents, &length, NULL, &gerr);
  }
  linux_stash_gerror(gerr);
  if (!ok || contents == NULL || length > (size_t)INT32_MAX) {
    g_free(contents);
    return moonbit_make_bytes_raw(0);
  }
  moonbit_bytes_t out = moonbit_make_bytes_raw((int32_t)length);
  if (length > 0) {
    memcpy(out, contents, length);
  }
  g_free(contents);
  return out;
}

MOONBIT_FFI_EXPORT int64_t mbt_gio_input_stream_read_into(
    void *stream_h, void *buf_arr, int32_t offset, int32_t max_len,
    void *cancel_h) {
  if (offset < 0 || max_len <= 0 || buf_arr == NULL) {
    return 0;
  }
  size_t total = linux_fixed_bytes_len(buf_arr);
  if ((size_t)offset >= total) {
    return 0;
  }
  void *ptr = linux_fixed_bytes_ptr(buf_arr);
  if (ptr == NULL) {
    return 0;
  }
  size_t avail = total - (size_t)offset;
  size_t count = (size_t)max_len < avail ? (size_t)max_len : avail;
  void *stream = linux_unwrap_gobject(stream_h);
  if (stream == NULL) {
    return -1;
  }
  void *cancel = linux_unwrap_gobject(cancel_h);
  uint8_t stack_buf[4096];
  uint8_t *heap_buf = NULL;
  uint8_t *dst = stack_buf;
  if (count > sizeof(stack_buf)) {
    heap_buf = (uint8_t *)malloc(count);
    if (heap_buf == NULL) {
      return -1;
    }
    dst = heap_buf;
  }
  void *gerr = NULL;
  int64_t n;
  {
    LINUX_GIL_RELEASE_SCOPE;
    n = g_input_stream_read(stream, dst, count, cancel, &gerr);
  }
  if (n > 0) {
    size_t copy_n = (size_t)n <= count ? (size_t)n : count;
    memcpy((uint8_t *)ptr + (size_t)offset, dst, copy_n);
  }
  free(heap_buf);
  linux_stash_gerror(gerr);
  return n;
}

MOONBIT_FFI_EXPORT int32_t mbt_gio_dbus_call_with_unix_fd_list_start(
    void *conn_h, moonbit_string_t bus_name, moonbit_string_t object_path,
    moonbit_string_t interface_name, moonbit_string_t method_name,
    void *params_h, void *reply_type_h, uint32_t flags, int32_t timeout_msec,
    void *fd_list_h, void *cancel_h, uint64_t cb_addr, uint64_t user_data) {
  void *conn = linux_unwrap_gobject(conn_h);
  LINUX_STR_TMP(c_bus, bus_name);
  LINUX_STR_TMP(c_path, object_path);
  LINUX_STR_TMP(c_iface, interface_name);
  LINUX_STR_TMP(c_method, method_name);
  if (conn == NULL || c_path == NULL || c_iface == NULL || c_method == NULL) {
    if (cb_addr != 0) {
      ((mbt_gio_ready_cb_t)(uintptr_t)cb_addr)(NULL, NULL,
                                               (void *)(uintptr_t)user_data);
    }
    return 0;
  }
  void *params = linux_unwrap_boxed(params_h);
  void *rtype = linux_unwrap_boxed(reply_type_h);
  void *fd_list = linux_unwrap_gobject(fd_list_h);
  void *cancel = linux_unwrap_gobject(cancel_h);
  {
    LINUX_GIL_RELEASE_SCOPE;
    g_dbus_connection_call_with_unix_fd_list(
        conn, c_bus, c_path, c_iface, c_method, params, rtype, (int)flags,
        (int)timeout_msec, fd_list, cancel, (void *)(uintptr_t)cb_addr,
        (void *)(uintptr_t)user_data);
  }
  return 1;
}

MOONBIT_FFI_EXPORT void *mbt_gio_dbus_call_with_unix_fd_list_finish(
    void *conn_h, void *res_h, uint64_t *out_fd_list_raw) {
  int has_out =
      (out_fd_list_raw != NULL && Moonbit_array_length(out_fd_list_raw) >= 1);
  if (has_out) {
    out_fd_list_raw[0] = 0;
  }
  void *conn = linux_unwrap_gobject(conn_h);
  void *res = linux_unwrap_gobject(res_h);
  if (conn == NULL || res == NULL) {
    return NULL;
  }
  void *out_fd_list = NULL;
  void *gerr = NULL;
  void *ret = NULL;
  {
    LINUX_GIL_RELEASE_SCOPE;
    ret = g_dbus_connection_call_with_unix_fd_list_finish(conn, &out_fd_list,
                                                          res, &gerr);
  }
  if (has_out) {
    out_fd_list_raw[0] = (uint64_t)(uintptr_t)out_fd_list;
  }
  linux_stash_gerror(gerr);
  return linux_wrap_variant_addr((uint64_t)(uintptr_t)ret, 1);
}
