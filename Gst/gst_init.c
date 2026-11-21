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
