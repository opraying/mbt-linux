///|
/// Hand-written Libadwaita (`Adw`) helpers (never overwritten by `LinuxTools`).

///|
/// Run the `Adw.Application` main loop (`g_application_run`).
pub fn Application::run(self : Application) -> Int {
  @LinuxRuntime.application_run(self)
}

///|
async fn Application::run_async_loop(
  self : Application,
  on_activate : async (Application, @LinuxRuntime.AsyncScope) -> Unit,
) -> Unit raise @LinuxRuntime.GError {
  ignore(self.as_gio_application().register())
  self.as_gio_application().hold()
  defer self.as_gio_application().release()
  let quit_cond = @LinuxRuntime.AsyncCond::new()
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
    @LinuxRuntime.disconnect(self, sid_rm)
    @LinuxRuntime.disconnect(self, sid_sd)
  }
  try {
    @LinuxRuntime.with_async_scope(async fn(scope) {
      on_activate(self, scope)
      while !closed.val && !self.as_gtk_application().get_windows().is_empty() {
        quit_cond.wait()
      }
      scope.return_immediately()
    })
  } catch {
    @LinuxRuntime.GError::Failed(_) as e => raise e
    e => abort("Adw.Application::run_async unexpected error: \{e}")
  }
}

///|
/// Run `Adw.Application` unified with `moonbitlang/core/async` (`GLibMainLoopDriver`).
/// Mirrors `@Gtk.Application::run_async`: registers the app, keeps `scope` live
/// until all application windows close (or `shutdown`), then drains remaining events.
pub fn Application::run_async(
  self : Application,
  on_activate : async (Application, @LinuxRuntime.AsyncScope) -> Unit,
) -> Unit {
  @LinuxRuntime.run_async_with_glib(async fn() {
    self.run_async_loop(on_activate) catch {
      e => abort("Adw.Application::run_async failed: \{e}")
    }
  })
  @LinuxRuntime.pump_glib_events_ms(0)
}

///|
/// Fallible variant of `Adw.Application::run_async` that propagates `@LinuxRuntime.GError`
/// raised during registration or `on_activate` back to the caller.
pub fn Application::try_run_async(
  self : Application,
  on_activate : async (Application, @LinuxRuntime.AsyncScope) -> Unit raise @LinuxRuntime.GError,
) -> Unit raise @LinuxRuntime.GError {
  defer @LinuxRuntime.pump_glib_events_ms(0)
  @LinuxRuntime.try_run_async(async fn() raise @LinuxRuntime.GError {
    self.run_async_loop(async fn(app, scope) { on_activate(app, scope) })
  })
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
