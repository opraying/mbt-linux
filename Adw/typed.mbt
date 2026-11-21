///|
/// Hand-written Libadwaita (`Adw`) helpers (never overwritten by `GtkTools`).

///|
/// Run the `Adw.Application` main loop (`g_application_run`).
pub fn Application::run(self : Application) -> Int {
  @GtkRuntime.application_run(self)
}

///|
/// Run `Adw.Application` unified with `moonbitlang/core/async` (`GLibMainLoopDriver`).
/// Mirrors `@Gtk.Application::run_async`: registers the app, keeps `scope` live
/// until all application windows close (or `shutdown`), then drains remaining events.
pub fn Application::run_async(
  self : Application,
  on_activate : async (Application, @GtkRuntime.AsyncScope) -> Unit,
) -> Unit {
  @GtkRuntime.run_async_with_glib(async fn() {
    try {
      ignore(self.as_gio_application().register())
    } catch {
      e => abort("Adw.Application::register failed: \{e}")
    }
    self.as_gio_application().hold()
    defer self.as_gio_application().release()
    let quit_cond = @GtkRuntime.AsyncCond::new()
    let closed : Ref[Bool] = { val: false }
    let sid_rm = self.as_gtk_application().connect_window_removed(fn(app, _win) {
      if app.get_windows().is_empty() {
        closed.val = true
        quit_cond.broadcast()
      }
    })
    let sid_sd = self.as_gio_application().connect_shutdown(fn(_app) {
      closed.val = true
      quit_cond.broadcast()
    })
    defer {
      @GtkRuntime.disconnect(self, sid_rm)
      @GtkRuntime.disconnect(self, sid_sd)
    }
    @GtkRuntime.with_async_scope(async fn(scope) {
      on_activate(self, scope)
      while !closed.val && !self.as_gtk_application().get_windows().is_empty() {
        quit_cond.wait()
      }
      scope.return_immediately()
    })
  })
  @GtkRuntime.pump_glib_events_ms(0)
}

///|
/// Convenience toggle between forced light (`ForceLight`) and dark (`ForceDark`) schemes.
pub fn StyleManager::set_prefer_dark(self : StyleManager, dark : Bool) -> Unit {
  self.set_color_scheme(if dark { ForceDark } else { ForceLight })
}

///|
/// Returns `true` when Libadwaita's effective appearance is dark.
pub fn StyleManager::is_dark(self : StyleManager) -> Bool {
  self.get_dark()
}

///|
#borrow(self_h, toast_h)
extern "C" fn c_adw_toast_overlay_add_toast(
  self_h : @GtkRuntime.GObjectHandle,
  toast_h : @GtkRuntime.GObjectHandle,
) -> Unit = "mbt_adw_toast_overlay_add_toast"

///|
/// Displays `toast` on the overlay (ref-counted safely across MoonBit GC and C).
pub fn ToastOverlay::add_toast(self : ToastOverlay, toast : Toast) -> Unit {
  c_adw_toast_overlay_add_toast(self.obj, toast.obj)
  @GtkRuntime.keep_alive_gobject(self.obj)
  @GtkRuntime.keep_alive_gobject(toast.obj)
}
