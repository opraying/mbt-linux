/*
 * C async shim bridging g_file_load_contents_async/_finish to
 * LinuxRuntime.GioAsyncBox. Headerless stable ABI matching Gio.generated.c.
 */
#include <moonbit.h>
#include <stddef.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>

int32_t linux_gil_release(void);
void linux_gil_restore_ptr(int32_t *token);
#define LINUX_GIL_RELEASE_SCOPE                                                \
  int32_t linux_gil_tok_ __attribute__((cleanup(linux_gil_restore_ptr),        \
                                        unused)) = linux_gil_release()

void *linux_unwrap_gobject(void *wrapped);
void *linux_wrap_variant_addr(uint64_t addr, int32_t transfer_full);
void *linux_fixed_bytes_ptr(void *arr);
size_t linux_fixed_bytes_len(void *arr);
void linux_stash_gerror(void *gerror);
void g_free(void *mem);
char *linux_string_to_utf8(moonbit_string_t s);
void *linux_unwrap_boxed(void *wrapped);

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

MOONBIT_FFI_EXPORT void mbt_gio_bus_get_start(int32_t bus_type, void *cancel_h,
                                              uint64_t cb_addr,
                                              uint64_t user_data) {
  void *cancel = linux_unwrap_gobject(cancel_h);
  LINUX_GIL_RELEASE_SCOPE;
  g_bus_get(bus_type, cancel, (void *)(uintptr_t)cb_addr,
            (void *)(uintptr_t)user_data);
}

MOONBIT_FFI_EXPORT void mbt_gio_file_load_contents_start(
    void *file_h, void *cancel_h, uint64_t cb_addr, uint64_t user_data) {
  void *file = linux_unwrap_gobject(file_h);
  void *cancel = linux_unwrap_gobject(cancel_h);
  LINUX_GIL_RELEASE_SCOPE;
  g_file_load_contents_async(file, cancel, (void *)(uintptr_t)cb_addr,
                             (void *)(uintptr_t)user_data);
}

MOONBIT_FFI_EXPORT moonbit_bytes_t mbt_gio_file_load_contents_finish(
    void *file_h, void *res_h) {
  void *file = linux_unwrap_gobject(file_h);
  void *res = linux_unwrap_gobject(res_h);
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
  if (offset < 0 || max_len <= 0) {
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
  void *cancel = linux_unwrap_gobject(cancel_h);
  void *gerr = NULL;
  int64_t n;
  moonbit_incref(buf_arr);
  {
    LINUX_GIL_RELEASE_SCOPE;
    n = g_input_stream_read(stream, (char *)ptr + offset, count, cancel,
                            &gerr);
  }
  moonbit_decref(buf_arr);
  linux_stash_gerror(gerr);
  return n;
}

MOONBIT_FFI_EXPORT void mbt_gio_dbus_call_with_unix_fd_list_start(
    void *conn_h, moonbit_string_t bus_name, moonbit_string_t object_path,
    moonbit_string_t interface_name, moonbit_string_t method_name,
    void *params_h, void *reply_type_h, uint32_t flags, int32_t timeout_msec,
    void *fd_list_h, void *cancel_h, uint64_t cb_addr, uint64_t user_data) {
  void *conn = linux_unwrap_gobject(conn_h);
  char *c_bus = linux_string_to_utf8(bus_name);
  char *c_path = linux_string_to_utf8(object_path);
  char *c_iface = linux_string_to_utf8(interface_name);
  char *c_method = linux_string_to_utf8(method_name);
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
  free(c_bus);
  free(c_path);
  free(c_iface);
  free(c_method);
}

MOONBIT_FFI_EXPORT void *mbt_gio_dbus_call_with_unix_fd_list_finish(
    void *conn_h, void *res_h, uint64_t *out_fd_list_raw) {
  void *conn = linux_unwrap_gobject(conn_h);
  void *res = linux_unwrap_gobject(res_h);
  void *out_fd_list = NULL;
  void *gerr = NULL;
  void *ret = NULL;
  {
    LINUX_GIL_RELEASE_SCOPE;
    ret = g_dbus_connection_call_with_unix_fd_list_finish(conn, &out_fd_list,
                                                          res, &gerr);
  }
  if (out_fd_list_raw != NULL) {
    out_fd_list_raw[0] = (uint64_t)(uintptr_t)out_fd_list;
  }
  linux_stash_gerror(gerr);
  return linux_wrap_variant_addr((uint64_t)(uintptr_t)ret, 1);
}
