/*
 * Headerless libsecret extra shims (GHashTable + SecretSchema builders and
 * nullable password lookup). No <libsecret/secret.h> or <glib.h> includes so
 * macOS->Linux zig cc cross-builds stay clean without a sysroot.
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

void *linux_unwrap_boxed(void *wrapped);
void *linux_unwrap_gobject(void *wrapped);
void *linux_wrap_boxed(void *ptr, size_t gtype, void *copy_fn, void *free_fn,
                       int32_t transfer_full);
void *linux_null_boxed(void);
void linux_stash_gerror(void *gerror);
char *linux_string_to_utf8(moonbit_string_t s);
moonbit_string_t linux_utf8_to_string(const char *p, int32_t free_after);
moonbit_string_t linux_null_string(void);
char **linux_strv_from_mbt(void *arr);
void linux_strv_free_temp(char **strv);

void *g_hash_table_new_full(void *hash_func, void *key_equal_func,
                            void *key_destroy_func, void *value_destroy_func);
int32_t g_hash_table_insert(void *hash_table, void *key, void *value);
void g_hash_table_unref(void *hash_table);
uint32_t g_str_hash(const void *v);
int32_t g_str_equal(const void *v1, const void *v2);
char *g_strdup(const char *str);
void g_free(void *mem);

size_t secret_schema_get_type(void);
void *secret_schema_ref(void *schema);
void secret_schema_unref(void *schema);
void *secret_schema_newv(const char *name, uint32_t flags,
                         void *attribute_names_and_types);
int32_t secret_password_storev_sync(void *schema, void *attributes,
                                    const char *collection, const char *label,
                                    const char *password, void *cancellable,
                                    void **error);
char *secret_password_lookupv_sync(void *schema, void *attributes,
                                   void *cancellable, void **error);
int32_t secret_password_clearv_sync(void *schema, void *attributes,
                                    void *cancellable, void **error);
void secret_password_free(char *password);

static void *mbt_secret_build_attr_table(void *keys_arr, void *vals_arr) {
  void *ht = g_hash_table_new_full((void *)g_str_hash, (void *)g_str_equal,
                                   (void *)g_free, (void *)g_free);
  char **keys = linux_strv_from_mbt(keys_arr);
  char **vals = linux_strv_from_mbt(vals_arr);
  if (keys != NULL && vals != NULL) {
    for (size_t i = 0; keys[i] != NULL && vals[i] != NULL; i++) {
      g_hash_table_insert(ht, g_strdup(keys[i]), g_strdup(vals[i]));
    }
  }
  linux_strv_free_temp(keys);
  linux_strv_free_temp(vals);
  return ht;
}

static void mbt_secret_secure_zero(void *p, size_t n) {
  if (p == NULL || n == 0) {
    return;
  }
  volatile uint8_t *vp = (volatile uint8_t *)p;
  for (size_t i = 0; i < n; i++) {
    vp[i] = 0;
  }
}

MOONBIT_FFI_EXPORT void *mbt_secret_schema_for_attributes(
    moonbit_string_t name_s, uint32_t flags, void *attr_names_arr) {
  char *name = linux_string_to_utf8(name_s);
  if (name == NULL) {
    return NULL;
  }
  void *ht = g_hash_table_new_full((void *)g_str_hash, (void *)g_str_equal,
                                   (void *)g_free, NULL);
  char **attrs = linux_strv_from_mbt(attr_names_arr);
  if (attrs != NULL) {
    for (size_t i = 0; attrs[i] != NULL; i++) {
      /* SECRET_SCHEMA_ATTRIBUTE_STRING = 0 */
      g_hash_table_insert(ht, g_strdup(attrs[i]), (void *)(intptr_t)0);
    }
  }
  linux_strv_free_temp(attrs);
  void *schema = NULL;
  {
    LINUX_GIL_RELEASE_SCOPE;
    schema = secret_schema_newv(name, flags, ht);
    g_hash_table_unref(ht);
  }
  free(name);
  if (schema == NULL) {
    return NULL;
  }
  return linux_wrap_boxed(schema, secret_schema_get_type(),
                          (void *)secret_schema_ref,
                          (void *)secret_schema_unref, 1);
}

MOONBIT_FFI_EXPORT int32_t mbt_secret_password_store_attrs_sync(
    void *schema_h, void *keys_arr, void *vals_arr,
    moonbit_string_t collection_s, moonbit_string_t label_s,
    moonbit_string_t password_s, void *cancel_h) {
  void *schema = linux_unwrap_boxed(schema_h);
  if (schema == NULL) {
    return 0;
  }
  void *cancel = linux_unwrap_gobject(cancel_h);
  char *collection = linux_string_to_utf8(collection_s);
  char *label = linux_string_to_utf8(label_s);
  char *password = linux_string_to_utf8(password_s);
  void *ht = mbt_secret_build_attr_table(keys_arr, vals_arr);
  void *gerr = NULL;
  int32_t ret = 0;
  {
    LINUX_GIL_RELEASE_SCOPE;
    ret = secret_password_storev_sync(schema, ht, collection,
                                      label != NULL ? label : "",
                                      password != NULL ? password : "", cancel,
                                      &gerr);
    g_hash_table_unref(ht);
  }
  free(collection);
  free(label);
  if (password != NULL) {
    mbt_secret_secure_zero(password, strlen(password));
    free(password);
  }
  linux_stash_gerror(gerr);
  return ret ? 1 : 0;
}

MOONBIT_FFI_EXPORT moonbit_string_t mbt_secret_password_lookup_attrs_sync(
    void *schema_h, void *keys_arr, void *vals_arr, void *cancel_h) {
  void *schema = linux_unwrap_boxed(schema_h);
  if (schema == NULL) {
    return linux_null_string();
  }
  void *cancel = linux_unwrap_gobject(cancel_h);
  void *ht = mbt_secret_build_attr_table(keys_arr, vals_arr);
  void *gerr = NULL;
  char *ret = NULL;
  {
    LINUX_GIL_RELEASE_SCOPE;
    ret = secret_password_lookupv_sync(schema, ht, cancel, &gerr);
    g_hash_table_unref(ht);
  }
  linux_stash_gerror(gerr);
  if (ret == NULL) {
    return linux_null_string();
  }
  moonbit_string_t out = linux_utf8_to_string(ret, 0);
  secret_password_free(ret);
  return out;
}

MOONBIT_FFI_EXPORT int32_t mbt_secret_password_clear_attrs_sync(
    void *schema_h, void *keys_arr, void *vals_arr, void *cancel_h) {
  void *schema = linux_unwrap_boxed(schema_h);
  if (schema == NULL) {
    return 0;
  }
  void *cancel = linux_unwrap_gobject(cancel_h);
  void *ht = mbt_secret_build_attr_table(keys_arr, vals_arr);
  void *gerr = NULL;
  int32_t ret = 0;
  {
    LINUX_GIL_RELEASE_SCOPE;
    ret = secret_password_clearv_sync(schema, ht, cancel, &gerr);
    g_hash_table_unref(ht);
  }
  linux_stash_gerror(gerr);
  return ret ? 1 : 0;
}
