/*
 * Hand-written Adw C shims for APIs requiring special ownership transfer
 * (e.g. `adw_toast_overlay_add_toast` taking `transfer full` on `AdwToast*`).
 * Headerless stable ABI matching Adw/adw.generated.c.
 */
#include <moonbit.h>

void *linux_unwrap_gobject(void *wrapped);
void *g_object_ref(void *object);
void adw_toast_overlay_add_toast(void *self, void *toast);

MOONBIT_FFI_EXPORT void mbt_adw_toast_overlay_add_toast(void *self_h,
                                                        void *toast_h) {
  void *overlay = linux_unwrap_gobject(self_h);
  void *toast = linux_unwrap_gobject(toast_h);
  if (overlay && toast) {
    adw_toast_overlay_add_toast(overlay, g_object_ref(toast));
  }
}
