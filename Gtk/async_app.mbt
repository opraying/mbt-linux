///|
/// - **Overlay**: raii-async
///
/// Unified GTK 4 + `moonbitlang/core/async` lifecycle helpers so UI apps run a
/// single cooperative main loop (`GLibMainLoopDriver`) and handle async actions,
/// Gio IO, and UI updates on the GTK main thread without polling or callback hell.

///|
async fn Application::run_async_loop(
  self : Application,
  on_activate : async (Application, @LinuxRuntime.AsyncScope) -> Unit,
) -> Unit raise @LinuxRuntime.GError {
  ignore(self.register())
  self.hold()
  defer self.release()
  let quit_cond = @LinuxRuntime.AsyncCond::new()
  let closed : Ref[Bool] = { val: false }
  let sid_rm = self.connect_window_removed(fn(app, _win) {
    if app.windows().is_empty() {
      closed.val = true
      quit_cond.broadcast()
    }
  })
  let sid_sd = self.connect_shutdown(fn(_app) {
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
      while !closed.val && !self.windows().is_empty() {
        quit_cond.wait()
      }
      scope.return_immediately()
    })
  } catch {
    @LinuxRuntime.GError::Failed(_) as e => raise e
    e => abort("Gtk.Application::run_async unexpected error: \{e}")
  }
}

///|
/// Run a GTK `Application` driven by `@LinuxRuntime.GLibMainLoopDriver`.
/// Registers `self`, executes `on_activate(self, scope)` on the main thread,
/// keeps the scope alive until all application windows close (or `shutdown`),
/// then cancels remaining background tasks cleanly before returning.
pub fn Application::run_async(
  self : Application,
  on_activate : async (Application, @LinuxRuntime.AsyncScope) -> Unit,
) -> Unit {
  @LinuxRuntime.run_async_with_glib(async fn() {
    self.run_async_loop(on_activate) catch {
      e => abort("Gtk.Application::run_async failed: \{e}")
    }
  })
  @LinuxRuntime.pump_glib_events_ms(0)
}

///|
/// Fallible variant of `Application::run_async` that propagates `@LinuxRuntime.GError`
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
/// Bind a `Button` click handler that spawns `f(btn)` directly inside `scope`
/// on the GTK main thread, allowing direct `await` of Gio async APIs and safe
/// immediate widget mutation.
pub fn Button::on_clicked_async(
  self : Button,
  scope : @LinuxRuntime.AsyncScope,
  f : async (Button) -> Unit,
) -> @LinuxRuntime.SignalHandlerId {
  self.connect_clicked(fn(btn) {
    scope.spawn_bg(async fn() { f(btn) })
  })
}

///|
/// Bridge `Button::clicked` signals into an `AsyncQueue[Button]` for
/// pull-based `while true { let btn = clicks.get() ... }` event loops.
/// When `capacity` is provided, uses a bounded `discard_oldest(capacity)` queue;
/// automatically closes the queue when `self` is disposed.
pub fn Button::clicks_stream(
  self : Button,
  capacity? : Int,
) -> (@LinuxRuntime.AsyncQueue[Button], @LinuxRuntime.SignalHandlerId) {
  let q : @LinuxRuntime.AsyncQueue[Button] = match capacity {
    Some(cap) => @LinuxRuntime.AsyncQueue::discard_oldest(cap)
    None => @LinuxRuntime.AsyncQueue::unbounded()
  }
  let sid = self.connect_clicked(fn(btn) {
    ignore(try { q.try_put(btn) } catch { _ => false })
  })
  @LinuxRuntime.on_dispose_weak(self, fn() { q.close() })
  (q, sid)
}