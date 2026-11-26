///|
/// A cancellable registration (signal handler, timer, …) returned by every
/// `on_<event>` helper (API_CONSISTENCY.md D6). `cancel()` is idempotent.
pub struct Subscription {
  priv cancel_fn : Ref[(() -> Unit)?]
  priv active_fn : () -> Bool
}

///|
/// Wrap a cancel action. `is_active` (optional) reports whether the
/// underlying registration is still live (defaults to "not cancelled yet").
pub fn Subscription::new(
  cancel : () -> Unit,
  is_active~ : () -> Bool = fn() { true },
) -> Subscription {
  { cancel_fn: { val: Some(cancel), }, active_fn: is_active, }
}

///|
/// Detach the registration. Safe to call more than once.
pub fn Subscription::cancel(self : Subscription) -> Unit {
  match self.cancel_fn.val {
    Some(f) => {
      self.cancel_fn.val = None
      f()
    }
    None => ()
  }
}

///|
/// `true` until `cancel()` is called or the registration ends on its own
/// (source object finalized, handler disconnected elsewhere, timer removed).
pub fn Subscription::is_active(self : Subscription) -> Bool {
  self.cancel_fn.val is Some(_) && (self.active_fn)()
}

///|
/// A no-op `Subscription` that is already inactive (`is_active() == false`).
pub fn Subscription::empty() -> Subscription {
  Subscription::new(fn() { () }, is_active=fn() { false })
}

///|
/// Combine multiple subscriptions into one. `cancel()` cancels every child
/// (idempotently), and `is_active()` is `true` while not cancelled and at
/// least one child remains active.
pub fn Subscription::combine(subs : Array[Subscription]) -> Subscription {
  let items = subs.copy()
  Subscription::new(
    fn() {
      for sub in items {
        sub.cancel()
      }
    },
    is_active=fn() { items.iter().any(fn(sub) { sub.is_active() }) },
  )
}

///|
/// A `Subscription` that disconnects this handler from `obj`. Holds `obj`
/// weakly, so storing the subscription inside the handler's closure does not
/// create a reference cycle.
pub fn[T : IsGObject] SignalHandlerId::to_subscription(
  self : SignalHandlerId,
  obj : T,
) -> Subscription {
  let weak = WeakRef::new(obj.as_gobject())
  let id = self
  Subscription::new(
    fn() {
      match weak.get() {
        Some(h) => if is_connected(h, id) { disconnect(h, id) }
        None => ()
      }
    },
    is_active=fn() {
      match weak.get() {
        Some(h) => is_connected(h, id)
        None => false
      }
    },
  )
}

///|
/// Call `f` every `interval_ms` milliseconds on the default main context
/// until the returned subscription is cancelled (`once=true`: a single call).
pub fn on_timeout(
  interval_ms : Int32,
  f : () -> Unit,
  once~ : Bool = false,
) -> Subscription {
  let alive : Ref[Bool] = { val: true, }
  let id = timeout_add(interval_ms.reinterpret_as_uint(), fn() {
    if !alive.val {
      return false
    }
    f()
    if once {
      alive.val = false
    }
    alive.val
  })
  Subscription::new(
    fn() {
      if alive.val {
        alive.val = false
        ignore(source_remove(id))
      }
    },
    is_active=fn() { alive.val },
  )
}
