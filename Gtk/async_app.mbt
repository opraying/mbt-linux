///|
/// Unified GTK 4 + `moonbitlang/core/async` lifecycle helpers so UI apps run a
/// single cooperative main loop (`GLibMainLoopDriver`) and handle async actions,
/// Gio IO, and UI updates on the GTK main thread without polling or callback hell.

///|
/// Run a GTK `Application` driven by `@GtkRuntime.GLibMainLoopDriver`.
/// Registers `self`, executes `on_activate(self, scope)` on the main thread,
/// keeps the scope alive until all application windows close (or `shutdown`),
/// then cancels remaining background tasks cleanly before returning.
pub fn Application::run_async(
  self : Application,
  on_activate : async (Application, @GtkRuntime.AsyncScope) -> Unit,
) -> Unit {
  @GtkRuntime.run_async_with_glib(async fn() {
    try {
      ignore(self.register())
    } catch {
      e => abort("Gtk.Application::register failed: \{e}")
    }
    self.hold()
    defer self.release()
    let quit_cond = @GtkRuntime.AsyncCond::new()
    let closed : Ref[Bool] = { val: false }
    let sid_rm = self.connect_window_removed(fn(app, _win) {
      if app.get_windows().is_empty() {
        closed.val = true
        quit_cond.broadcast()
      }
    })
    let sid_sd = self.connect_shutdown(fn(_app) {
      closed.val = true
      quit_cond.broadcast()
    })
    defer {
      @GtkRuntime.disconnect(self, sid_rm)
      @GtkRuntime.disconnect(self, sid_sd)
    }
    @GtkRuntime.with_async_scope(async fn(scope) {
      on_activate(self, scope)
      while !closed.val && !self.get_windows().is_empty() {
        quit_cond.wait()
      }
      scope.return_immediately()
    })
  })
  @GtkRuntime.pump_glib_events_ms(0)
}

///|
/// Bind a `Button` click handler that spawns `f(btn)` directly inside `scope`
/// on the GTK main thread, allowing direct `await` of Gio async APIs and safe
/// immediate widget mutation.
pub fn Button::on_clicked_async(
  self : Button,
  scope : @GtkRuntime.AsyncScope,
  f : async (Button) -> Unit,
) -> @GtkRuntime.SignalHandlerId {
  self.connect_clicked(fn(btn) {
    scope.spawn_bg(async fn() { f(btn) })
  })
}

///|
/// Bridge `Button::clicked` signals into an `AsyncQueue[Button]` for
/// pull-based `while true { let btn = clicks.get() ... }` event loops.
pub fn Button::clicks_stream(
  self : Button,
) -> (@GtkRuntime.AsyncQueue[Button], @GtkRuntime.SignalHandlerId) {
  let q : @GtkRuntime.AsyncQueue[Button] = @GtkRuntime.AsyncQueue::unbounded()
  let sid = self.connect_clicked(fn(btn) {
    ignore(try { q.try_put(btn) } catch { _ => false })
  })
  (q, sid)
}
