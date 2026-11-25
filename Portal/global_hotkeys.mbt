///|
/// - **Overlay**: raii-async
///
/// High-level ergonomic global hotkeys session wrapper over
/// `org.freedesktop.portal.GlobalShortcuts`.

///|
/// Managed `org.freedesktop.portal.GlobalShortcuts` session that binds
/// shortcuts, routes session-filtered `Activated` / `Deactivated` callbacks,
/// and cancels all subscriptions on `close()` / `close_async()`.
pub struct GlobalShortcutsSession {
  priv client : PortalClient
  priv session_handle : String
  priv sender : String
  priv subs : Array[@LinuxRuntime.Subscription]
  priv mut closed : Bool
}

///|
/// Open a new `org.freedesktop.portal.GlobalShortcuts` session using `client`.
pub async fn GlobalShortcutsSession::open(
  client : PortalClient,
  cancellable? : &@Gio.IsCancellable,
) -> GlobalShortcutsSession raise @LinuxRuntime.GError {
  let handle = client.shortcuts_create_session(cancellable?)
  {
    client,
    session_handle: handle,
    sender: desktop_portal_bus,
    subs: [],
    closed: false,
  }
}

///|
/// Connect to the user's session D-Bus and open a new `GlobalShortcutsSession`.
pub async fn GlobalShortcutsSession::open_default(
  cancellable? : &@Gio.IsCancellable,
) -> GlobalShortcutsSession raise @LinuxRuntime.GError {
  let client = PortalClient::connect_session_async(cancellable?)
  GlobalShortcutsSession::open(client, cancellable?)
}

///|
/// Wrap an existing `session_handle` (useful for tests or custom D-Bus senders).
pub fn GlobalShortcutsSession::from_handle(
  client : PortalClient,
  session_handle : String,
  sender? : String = desktop_portal_bus,
) -> GlobalShortcutsSession {
  { client, session_handle, sender, subs: [], closed: false }
}

///|
/// Convenience method on `PortalClient` to open a managed `GlobalShortcutsSession`.
pub async fn PortalClient::open_global_shortcuts(
  self : PortalClient,
  cancellable? : &@Gio.IsCancellable,
) -> GlobalShortcutsSession raise @LinuxRuntime.GError {
  GlobalShortcutsSession::open(self, cancellable?)
}

///|
/// D-Bus object path of the underlying portal session.
pub fn GlobalShortcutsSession::handle(self : GlobalShortcutsSession) -> String {
  self.session_handle
}

///|
/// Underlying `PortalClient`.
pub fn GlobalShortcutsSession::client(
  self : GlobalShortcutsSession,
) -> PortalClient {
  self.client
}

///|
/// Return `true` after `close()` or `close_async()` has been called.
pub fn GlobalShortcutsSession::is_closed(self : GlobalShortcutsSession) -> Bool {
  self.closed
}

///|
/// Bind `shortcuts` to this session (`GlobalShortcuts.BindShortcuts`).
pub async fn GlobalShortcutsSession::bind(
  self : GlobalShortcutsSession,
  shortcuts : Array[ShortcutSpec],
  parent_window? : String = "",
  cancellable? : &@Gio.IsCancellable,
) -> Array[BoundShortcut] raise @LinuxRuntime.GError {
  if self.closed {
    raise portal_error(2U, "GlobalShortcutsSession is closed")
  }
  self.client.shortcuts_bind(
    self.session_handle,
    shortcuts,
    parent_window~,
    cancellable?,
  )
}

///|
/// Convenience helper to bind a single shortcut descriptor to this session.
pub async fn GlobalShortcutsSession::bind_one(
  self : GlobalShortcutsSession,
  id : String,
  description : String,
  preferred_trigger? : String,
  parent_window? : String = "",
  cancellable? : &@Gio.IsCancellable,
) -> Array[BoundShortcut] raise @LinuxRuntime.GError {
  self.bind(
    [ShortcutSpec::new(id, description, preferred_trigger?)],
    parent_window~,
    cancellable?,
  )
}

///|
/// List shortcuts currently bound in this session (`GlobalShortcuts.ListShortcuts`).
pub async fn GlobalShortcutsSession::list(
  self : GlobalShortcutsSession,
  cancellable? : &@Gio.IsCancellable,
) -> Array[BoundShortcut] raise @LinuxRuntime.GError {
  if self.closed {
    raise portal_error(2U, "GlobalShortcutsSession is closed")
  }
  self.client.shortcuts_list(self.session_handle, cancellable?)
}

///|
/// Subscribe to `Activated` events scoped strictly to this session's
/// `session_handle`, delivering `(shortcut_id, timestamp)`.
pub fn GlobalShortcutsSession::on_activated(
  self : GlobalShortcutsSession,
  f : (String, UInt64) -> Unit,
) -> @LinuxRuntime.Subscription {
  let expected_handle = self.session_handle
  let sub = connect_shortcut_activated(
    self.client.connection(),
    sender=self.sender,
    fn(sh, id, ts, _opts) {
      if sh == expected_handle {
        f(id, ts)
      }
    },
  )
  self.subs.push(sub)
  sub
}

///|
/// Subscribe to `Deactivated` events scoped strictly to this session's
/// `session_handle`, delivering `(shortcut_id, timestamp)`.
pub fn GlobalShortcutsSession::on_deactivated(
  self : GlobalShortcutsSession,
  f : (String, UInt64) -> Unit,
) -> @LinuxRuntime.Subscription {
  let expected_handle = self.session_handle
  let sub = connect_shortcut_deactivated(
    self.client.connection(),
    sender=self.sender,
    fn(sh, id, ts, _opts) {
      if sh == expected_handle {
        f(id, ts)
      }
    },
  )
  self.subs.push(sub)
  sub
}

///|
/// Subscribe to `Activated` (and optional `Deactivated`) events for a single
/// `shortcut_id` within this session. Cancelling the returned `Subscription`
/// disconnects both listeners.
pub fn GlobalShortcutsSession::on_shortcut(
  self : GlobalShortcutsSession,
  shortcut_id : String,
  on_activate : (UInt64) -> Unit,
  on_deactivate? : (UInt64) -> Unit,
) -> @LinuxRuntime.Subscription {
  let sub_act = self.on_activated(fn(id, ts) {
    if id == shortcut_id {
      on_activate(ts)
    }
  })
  match on_deactivate {
    Some(deact) => {
      let sub_deact = self.on_deactivated(fn(id, ts) {
        if id == shortcut_id {
          deact(ts)
        }
      })
      @LinuxRuntime.Subscription::new(fn() {
        sub_act.cancel()
        sub_deact.cancel()
      })
    }
    None => sub_act
  }
}

///|
/// Synchronously cancel all active shortcut signal subscriptions and mark this
/// session closed.
pub fn GlobalShortcutsSession::close(self : GlobalShortcutsSession) -> Unit {
  if self.closed {
    return
  }
  self.closed = true
  for sub in self.subs {
    sub.cancel()
  }
  self.subs.clear()
}

///|
/// Cancel all subscriptions and request `org.freedesktop.portal.Session.Close`
/// on the portal session object (best-effort; ignores D-Bus errors).
pub async fn GlobalShortcutsSession::close_async(
  self : GlobalShortcutsSession,
  cancellable? : &@Gio.IsCancellable,
) -> Unit noraise {
  if self.closed {
    return
  }
  self.close()
  ignore(
    self.client.connection().call_method_async(
      Some(self.sender),
      self.session_handle,
      "org.freedesktop.portal.Session",
      "Close",
      cancellable?,
    ) catch {
      _ => return
    },
  )
}
