///|
/// - **Overlay**: higher-order
///
/// Hand-written Typed helpers for `Gtk` (never overwritten by `LinuxTools`).

///|
/// Run the GTK application's main loop (`g_application_run(app, 0, NULL)`).
pub fn Application::run(self : Application) -> Int32 {
  @LinuxRuntime.application_run(self)
}

///|
/// Run a GTK application (API_CONSISTENCY.md D2): create `Gtk.Application`
/// with `app_id`, call `on_activate(app)` on every `"activate"`, run the main
/// loop and exit the process with its status when it is non-zero.
///
/// ```moonbit nocheck
/// fn main {
///   @Gtk.run_app("org.example.Hello", on_activate=fn(app) {
///     let win = @Gtk.ApplicationWindow::new(app)
///     win.set_title("Hello")
///     win.set_child(Some(@Gtk.Label::new("Hello from MoonBit")))
///     win.present()
///   })
/// }
/// ```
pub fn run_app(
  app_id : String,
  on_activate~ : (Application) -> Unit,
  flags~ : @Gio.ApplicationFlags = @Gio.ApplicationFlags::empty(),
  non_unique~ : Bool = false,
) -> Unit {
  let eff_flags = if non_unique {
    flags | @Gio.ApplicationFlags::non_unique()
  } else {
    flags
  }
  let app = Application::new(app_id, flags=eff_flags)
  let sub = app.on_activate(on_activate)
  let rc = app.run()
  sub.cancel()
  if rc != 0 {
    @LinuxRuntime.exit_process(rc)
  }
}

///|
/// Async twin of `run_app`: `on_activate(app, scope)` runs on the GTK main
/// thread inside an `AsyncScope` that lives until the last window closes
/// (see `Application::run_async`).
pub fn run_app_async(
  app_id : String,
  on_activate : async (Application, @LinuxRuntime.AsyncScope) -> Unit,
  flags~ : @Gio.ApplicationFlags = @Gio.ApplicationFlags::empty(),
  non_unique~ : Bool = false,
) -> Unit {
  let eff_flags = if non_unique {
    flags | @Gio.ApplicationFlags::non_unique()
  } else {
    flags
  }
  Application::new(app_id, flags=eff_flags).run_async(on_activate)
}

///|
/// `"activate"` handler receiving the concrete `Gtk.Application`.
pub fn Application::on_activate(
  self : Application,
  f : (Application) -> Unit,
) -> @LinuxRuntime.Subscription {
  self.connect_activate(f).to_subscription(self)
}

///|
/// `"clicked"` (D6 habit helper; the native `connect_clicked` stays).
pub fn Button::on_click(
  self : Button,
  f : (Button) -> Unit,
) -> @LinuxRuntime.Subscription {
  self.connect_clicked(f).to_subscription(self)
}

///|
/// `"clicked"` on a `ToggleButton`.
pub fn ToggleButton::on_click(
  self : ToggleButton,
  f : (ToggleButton) -> Unit,
) -> @LinuxRuntime.Subscription {
  self.connect_clicked(f).to_subscription(self)
}

///|
/// `"toggled"` on a `ToggleButton`.
pub fn ToggleButton::on_toggled(
  self : ToggleButton,
  f : (ToggleButton) -> Unit,
) -> @LinuxRuntime.Subscription {
  self.connect_toggled(f).to_subscription(self)
}

///|
/// `"toggled"` on a `CheckButton`.
pub fn CheckButton::on_toggled(
  self : CheckButton,
  f : (CheckButton) -> Unit,
) -> @LinuxRuntime.Subscription {
  self.connect_toggled(f).to_subscription(self)
}

///|
/// `"close-request"`: return `true` to keep the window open.
pub fn Window::on_close_request(
  self : Window,
  f : (Window) -> Bool,
) -> @LinuxRuntime.Subscription {
  self.connect_close_request(f).to_subscription(self)
}

///|
/// `"close-request"` on an `ApplicationWindow`.
pub fn ApplicationWindow::on_close_request(
  self : ApplicationWindow,
  f : (ApplicationWindow) -> Bool,
) -> @LinuxRuntime.Subscription {
  self.connect_close_request(f).to_subscription(self)
}

///|
/// `"changed"` on any `Editable`.
pub fn Editable::on_changed(
  self : Editable,
  f : (Editable) -> Unit,
) -> @LinuxRuntime.Subscription {
  self.connect_changed(f).to_subscription(self)
}

///|
/// `"changed"` on an `Entry`.
pub fn Entry::on_changed(
  self : Entry,
  f : (Entry) -> Unit,
) -> @LinuxRuntime.Subscription {
  self.connect_changed(f).to_subscription(self)
}

///|
/// Subscribe to `"activate"` on `self` (e.g. pressing Enter/Return), passing
/// the current entry text to `callback`. Returns a disposable
/// `@LinuxRuntime.Subscription`.
pub fn Entry::on_submit(
  self : Entry,
  callback : (String) -> Unit,
) -> @LinuxRuntime.Subscription {
  self.connect_activate(fn(e) { callback(e.text()) }).to_subscription(self)
}

///|
/// `"changed"` on a `SearchEntry`.
pub fn SearchEntry::on_changed(
  self : SearchEntry,
  f : (SearchEntry) -> Unit,
) -> @LinuxRuntime.Subscription {
  self.connect_changed(f).to_subscription(self)
}

///|
/// `"changed"` on a `PasswordEntry`.
pub fn PasswordEntry::on_changed(
  self : PasswordEntry,
  f : (PasswordEntry) -> Unit,
) -> @LinuxRuntime.Subscription {
  self.connect_changed(f).to_subscription(self)
}

///|
/// Set the maximum character length on `self`'s internal editable `Text` delegate.
pub fn PasswordEntry::set_max_length(self : PasswordEntry, max : Int32) -> Unit {
  match self.delegate() {
    Some(del) =>
      match Text::cast(del) {
        Some(text) => text.set_max_length(max)
        None => ()
      }
    None => ()
  }
}

///|
/// `"state-set"` on a `Switch`: return `true` to stop the default handler.
pub fn Switch::on_state_set(
  self : Switch,
  f : (Switch, Bool) -> Bool,
) -> @LinuxRuntime.Subscription {
  self.connect_state_set(f).to_subscription(self)
}

///|
/// `"value-changed"` on a `Range`.
pub fn Range::on_value_changed(
  self : Range,
  f : (Range) -> Unit,
) -> @LinuxRuntime.Subscription {
  self.connect_value_changed(f).to_subscription(self)
}

///|
/// `"value-changed"` on a `Scale`.
pub fn Scale::on_value_changed(
  self : Scale,
  f : (Scale) -> Unit,
) -> @LinuxRuntime.Subscription {
  self.connect_value_changed(f).to_subscription(self)
}

///|
/// `"value-changed"` on a `SpinButton`.
pub fn SpinButton::on_value_changed(
  self : SpinButton,
  f : (SpinButton) -> Unit,
) -> @LinuxRuntime.Subscription {
  self.connect_value_changed(f).to_subscription(self)
}

///|
fn[C : IsEventController] widget_controller_subscription(
  widget : Widget,
  ctrl : C,
  sid : @LinuxRuntime.SignalHandlerId,
) -> @LinuxRuntime.Subscription {
  widget.add_controller(ctrl)
  let weak_widget = @LinuxRuntime.WeakRef::new(widget.as_gobject())
  let weak_ctrl = @LinuxRuntime.WeakRef::new(
    @LinuxRuntime.IsGObject::as_gobject(ctrl),
  )
  @LinuxRuntime.Subscription::new(
    fn() {
      match weak_ctrl.get() {
        Some(ch) => {
          if @LinuxRuntime.is_connected(ch, sid) {
            @LinuxRuntime.disconnect(ch, sid)
          }
          match weak_widget.get() {
            Some(wh) =>
              Widget::from_gobject(wh).remove_controller(
                EventController::from_gobject(ch),
              )
            None => ()
          }
        }
        None => ()
      }
    },
    is_active=fn() {
      match (weak_widget.get(), weak_ctrl.get()) {
        (Some(_), Some(ch)) => @LinuxRuntime.is_connected(ch, sid)
        _ => false
      }
    },
  )
}

///|
/// Attach an `EventControllerKey` listening to `"key-pressed"` on `self`.
/// `cancel()` disconnects the handler and removes the controller from `self`.
pub fn Widget::on_key_pressed(
  self : Widget,
  handler : (UInt32, UInt32, @Gdk.ModifierType) -> Bool,
) -> @LinuxRuntime.Subscription {
  let ctrl = EventControllerKey::new()
  let sid = ctrl.connect_key_pressed(fn(_c, keyval, keycode, state) {
    handler(keyval, keycode, state)
  })
  widget_controller_subscription(self, ctrl, sid)
}

///|
/// Attach an `EventControllerKey` listening to `"key-released"` on `self`.
/// `cancel()` disconnects the handler and removes the controller from `self`.
pub fn Widget::on_key_released(
  self : Widget,
  handler : (UInt32, UInt32, @Gdk.ModifierType) -> Unit,
) -> @LinuxRuntime.Subscription {
  let ctrl = EventControllerKey::new()
  let sid = ctrl.connect_key_released(fn(_c, keyval, keycode, state) {
    handler(keyval, keycode, state)
  })
  widget_controller_subscription(self, ctrl, sid)
}

///|
/// Attach an `EventControllerMotion` listening to `"motion"` on `self`.
/// `cancel()` disconnects the handler and removes the controller from `self`.
pub fn Widget::on_pointer_motion(
  self : Widget,
  handler : (Double, Double) -> Unit,
) -> @LinuxRuntime.Subscription {
  let ctrl = EventControllerMotion::new()
  let sid = ctrl.connect_motion(fn(_c, x, y) { handler(x, y) })
  widget_controller_subscription(self, ctrl, sid)
}

///|
/// Attach an `EventControllerMotion` listening to `"enter"` on `self`.
/// `cancel()` disconnects the handler and removes the controller from `self`.
pub fn Widget::on_pointer_enter(
  self : Widget,
  handler : (Double, Double) -> Unit,
) -> @LinuxRuntime.Subscription {
  let ctrl = EventControllerMotion::new()
  let sid = ctrl.connect_enter(fn(_c, x, y) { handler(x, y) })
  widget_controller_subscription(self, ctrl, sid)
}

///|
/// Attach an `EventControllerMotion` listening to `"leave"` on `self`.
/// `cancel()` disconnects the handler and removes the controller from `self`.
pub fn Widget::on_pointer_leave(
  self : Widget,
  handler : () -> Unit,
) -> @LinuxRuntime.Subscription {
  let ctrl = EventControllerMotion::new()
  let sid = ctrl.connect_leave(fn(_c) { handler() })
  widget_controller_subscription(self, ctrl, sid)
}

///|
/// Attach an `EventControllerScroll` listening to `"scroll"` on `self`.
/// `cancel()` disconnects the handler and removes the controller from `self`.
pub fn Widget::on_scroll(
  self : Widget,
  flags~ : EventControllerScrollFlags = EventControllerScrollFlags::both_axes(),
  handler : (Double, Double) -> Bool,
) -> @LinuxRuntime.Subscription {
  let ctrl = EventControllerScroll::new(flags)
  let sid = ctrl.connect_scroll(fn(_c, dx, dy) { handler(dx, dy) })
  widget_controller_subscription(self, ctrl, sid)
}

///|
/// Attach a `GestureClick` listening to `"pressed"` on `self`.
/// `cancel()` disconnects the handler and removes the controller from `self`.
pub fn Widget::on_click_gesture(
  self : Widget,
  button~ : UInt32 = 1U,
  handler : (Int32, Double, Double) -> Unit,
) -> @LinuxRuntime.Subscription {
  let ctrl = GestureClick::new()
  ctrl.set_button(button)
  let sid = ctrl.connect_pressed(fn(_g, n_press, x, y) {
    handler(n_press, x, y)
  })
  widget_controller_subscription(self, ctrl, sid)
}

///|
/// Register a frame tick callback (`Widget::add_tick_callback`) on `self`.
/// `cancel()` removes the tick callback (idempotently).
pub fn Widget::on_tick(
  self : Widget,
  handler : (Widget, @Gdk.FrameClock) -> Bool,
) -> @LinuxRuntime.Subscription {
  let alive : Ref[Bool] = { val: true, }
  let id = self.add_tick_callback(fn(w, fc) {
    if !alive.val {
      return false
    }
    let cont = handler(w, fc)
    if !cont {
      alive.val = false
    }
    cont
  })
  let weak_widget = @LinuxRuntime.WeakRef::new(self.as_gobject())
  @LinuxRuntime.Subscription::new(
    fn() {
      if alive.val {
        alive.val = false
        match weak_widget.get() {
          Some(wh) => Widget::from_gobject(wh).remove_tick_callback(id)
          None => ()
        }
      }
    },
    is_active=fn() { alive.val && weak_widget.get() is Some(_) },
  )
}

///|
/// Register a per-frame display callback on `self`, passing the frame clock's
/// timestamp in milliseconds (`fc.frame_time().to_double() / 1000.0`).
pub fn Widget::on_display_frame(
  self : Widget,
  handler : (Double) -> Unit,
) -> @LinuxRuntime.Subscription {
  self.on_tick(fn(_w, fc) {
    handler(fc.frame_time().to_double() / 1000.0)
    true
  })
}

///|
/// Register a per-frame display callback on any `IsWidget`, passing the frame
/// clock's timestamp in milliseconds.
pub fn[W : IsWidget] on_display_frame(
  widget : W,
  handler : (Double) -> Unit,
) -> @LinuxRuntime.Subscription {
  widget.as_gtk_widget().on_display_frame(handler)
}

///|
/// Set a standard CSS cursor by name (e.g. `"pointer"`, `"text"`, `"grab"`).
/// Uses `Gdk.Cursor::new_from_name(name, None)` -> `widget.set_cursor(...)`.
pub fn Widget::set_standard_cursor(self : Widget, name : String) -> Unit {
  match @Gdk.Cursor::new_from_name(name) {
    Some(c) => self.set_cursor(Some(c))
    None => self.set_cursor((None : &@Gdk.IsCursor?))
  }
}

///|
/// Attach a `Gtk.DropTarget` accepting `Gdk.FileList` (`Gdk.DragAction::copy()`).
/// Invokes `handler(paths, x, y)` on drop with local file paths (or URIs for
/// non-local files). `cancel()` disconnects and removes the controller.
pub fn Widget::on_file_drop(
  self : Widget,
  handler : (Array[String], Double, Double) -> Bool,
) -> @LinuxRuntime.Subscription {
  let dt = DropTarget::new(
    @Gdk.FileList::static_gtype(),
    actions=@Gdk.DragAction::copy(),
  )
  let sid = dt.connect_drop(fn(_dt, val, x, y) {
    match (val.get_boxed() : @Gdk.FileList?) {
      Some(fl) => {
        let paths : Array[String] = []
        for f in fl.files() {
          match f.path() {
            Some(p) => paths.push(p)
            None => paths.push(f.uri())
          }
        }
        @LinuxRuntime.keep_alive_boxed(val.as_boxed())
        handler(paths, x, y)
      }
      None => false
    }
  })
  widget_controller_subscription(self, dt, sid)
}

///|
/// Show a `Gtk.PopoverMenu` backed by `Gio.Menu` and `Gio.SimpleActionGroup`
/// at widget coordinates `(x, y)`. `cancel()` (or closing the popover) pops down,
/// disconnects handlers, removes the action group, and unparents the popover.
pub fn Widget::popup_context_menu(
  self : Widget,
  items : ArrayView[(String, () -> Unit)],
  x : Double,
  y : Double,
) -> @LinuxRuntime.Subscription {
  if items.is_empty() {
    return @LinuxRuntime.Subscription::empty()
  }
  let menu = @Gio.Menu::new()
  let group = @Gio.SimpleActionGroup::new()
  let act_sids : Array[(@Gio.SimpleAction, @LinuxRuntime.SignalHandlerId)] = []
  for i, item in items {
    let action_name = "item_\{i}"
    let act = @Gio.SimpleAction::new(action_name)
    let cb = item.1
    let sid = act.connect_activate(fn(_a, _param) { cb() })
    act_sids.push((act, sid))
    group.add_action(act)
    menu.append(Some(item.0), detailed_action="ctx.\{action_name}")
  }
  let popover = PopoverMenu::new_from_model(Some(menu))
  popover.insert_action_group("ctx", group~)
  popover.set_parent(self)
  popover.set_pointing_to(
    Some(@Gdk.Rectangle::new(x=x.to_int(), y=y.to_int(), width=1, height=1)),
  )

  let active : Ref[Bool] = { val: true, }
  let weak_pop = @LinuxRuntime.WeakRef::new(popover.as_gobject())
  let closed_sid : Ref[@LinuxRuntime.SignalHandlerId?] = { val: None, }

  let cleanup = fn() {
    if active.val {
      active.val = false
      for pair in act_sids {
        if @LinuxRuntime.is_connected(pair.0, pair.1) {
          @LinuxRuntime.disconnect(pair.0, pair.1)
        }
      }
      act_sids.clear()
      match weak_pop.get() {
        Some(ph) => {
          let pop = PopoverMenu::from_gobject(ph)
          match closed_sid.val {
            Some(csid) =>
              if @LinuxRuntime.is_connected(pop, csid) {
                @LinuxRuntime.disconnect(pop, csid)
              }
            None => ()
          }
          pop.insert_action_group("ctx")
          if pop.parent() is Some(_) {
            pop.popdown()
            pop.unparent()
          }
        }
        None => ()
      }
    }
  }

  closed_sid.val = Some(
    popover.connect_closed(fn(_p) {
      ignore(
        @LinuxRuntime.idle_add(fn() {
          cleanup()
          false
        }),
      )
    }),
  )
  popover.popup()

  @LinuxRuntime.Subscription::new(cleanup, is_active=fn() {
    active.val && weak_pop.get() is Some(_)
  })
}

///|
/// Create a `GtkStringList` populated with `strings` (`ArrayView[String]` -> `GStrv`).
pub fn StringList::from_array(strings : ArrayView[String]) -> StringList {
  StringList::new(Some(strings))
}

///|
/// Number of strings in `self`.
pub fn StringList::length(self : StringList) -> Int32 {
  self.n_items().reinterpret_as_int()
}

///|
/// `true` when `self` has no strings.
pub fn StringList::is_empty(self : StringList) -> Bool {
  self.n_items() == 0U
}

///|
/// Index a string (`list[i]`) safely; returns `None` when out of bounds.
#alias("_[_]")
pub fn StringList::at(self : StringList, index : Int32) -> String? {
  if index < 0 {
    None
  } else {
    self.get_string(index.reinterpret_as_uint())
  }
}

///|
/// Replace the string at `index` (`list[i] = value`); ignores out-of-bounds indices.
#alias("_[_]=_")
pub fn StringList::set(
  self : StringList,
  index : Int32,
  value : String,
) -> Unit {
  if index >= 0 && index < self.length() {
    self.splice(index.reinterpret_as_uint(), 1U, additions=[value])
  }
}

///|
/// Lazy `Iter` over the strings in `self`.
pub fn StringList::iter(self : StringList) -> Iter[String] {
  let n = self.n_items()
  let mut i = 0U
  Iter(
    fn() {
      while i < n {
        let cur = i
        i = i + 1U
        match self.get_string(cur) {
          Some(s) => return Some(s)
          None => ()
        }
      }
      None
    },
    size_hint=n.reinterpret_as_int(),
  )
}

///|
/// Load CSS stylesheet rules from a MoonBit `String`.
pub fn CssProvider::load_from_css(self : CssProvider, css : String) -> Unit {
  self.load_from_string(css)
}

///|
/// Attach a `StyleProvider` (such as `CssProvider`) to `display`.
pub fn add_css_provider_for_display(
  display : &@Gdk.IsDisplay,
  provider : &IsStyleProvider,
  priority~ : UInt32 = STYLE_PROVIDER_PRIORITY_APPLICATION.reinterpret_as_uint(),
) -> Unit {
  StyleContext::add_provider_for_display(display, provider, priority)
}

///|
/// Lazy `Iter[Widget]` over direct child widgets of any `IsWidget` container.
pub fn[W : IsWidget] widget_children(widget : W) -> Iter[Widget] {
  let mut cur : Widget? = widget.first_child()
  Iter(fn() {
    match cur {
      Some(w) => {
        cur = w.next_sibling()
        Some(w)
      }
      None => None
    }
  })
}

///|
/// Lazy `Iter[Widget]` over direct children of `self`.
pub fn Widget::children(self : Widget) -> Iter[Widget] {
  widget_children(self)
}

///|
/// Start registering a custom `GtkWidget` subclass named `name`.
pub fn Widget::subclass(name : String) -> @LinuxRuntime.SubclassBuilder {
  @LinuxRuntime.SubclassBuilder::new(name, Widget::static_gtype())
}

///|
/// Parse a GtkBuilder UI XML definition from a MoonBit `String` using exact UTF-8 byte length.
pub fn Builder::from_xml(xml : String) -> Builder {
  let byte_len = @LinuxRuntime.utf8_bytes(xml).length().to_int64()
  Builder::new_from_string(xml, byte_len)
}

///|
/// Look up an object by `id` in `self` and downcast it to `T`.
pub fn[T : @LinuxRuntime.GObjectClass] Builder::get(
  self : Builder,
  id : String,
) -> T? {
  match self.get_object(id) {
    Some(obj) => @LinuxRuntime.cast(obj)
    None => None
  }
}

///|
/// Type-safe wrapper over `Gtk.SignalListItemFactory` pairing `Item` model objects
/// with `Widget` row widgets.
pub struct TypedListItemFactory[Item, Widget] {
  priv inner : SignalListItemFactory
  priv _phantom : ((Item, Widget) -> Unit)?
}

///|
fn[Item : @LinuxRuntime.GObjectClass, Widget : @LinuxRuntime.GObjectClass] with_list_item_pair(
  obj : @GObject.Object,
  f : (Item, Widget) -> Unit,
) -> Unit {
  let list_item : ListItem = @LinuxRuntime.cast(obj).unwrap()
  match (list_item.item(), list_item.child()) {
    (Some(raw_item), Some(raw_child)) =>
      match
        (
          (@LinuxRuntime.cast(raw_item) : Item?),
          (@LinuxRuntime.cast(raw_child) : Widget?),
        ) {
        (Some(item), Some(widget)) => f(item, widget)
        _ => ()
      }
    _ => ()
  }
}

///|
/// Create a `TypedListItemFactory[Item, Widget]` backed by `Gtk.SignalListItemFactory`.
pub fn[
  Item : @LinuxRuntime.GObjectClass,
  Widget : IsWidget + @LinuxRuntime.GObjectClass,
] TypedListItemFactory::new(
  setup~ : () -> Widget,
  bind~ : (Item, Widget) -> Unit,
  unbind? : (Item, Widget) -> Unit,
  teardown? : (Widget) -> Unit,
) -> TypedListItemFactory[Item, Widget] {
  let factory = SignalListItemFactory::new()
  ignore(
    factory.connect_setup(fn(_f, obj) {
      let list_item : ListItem = @LinuxRuntime.cast(obj).unwrap()
      list_item.set_child(Some(setup()))
    }),
  )
  ignore(factory.connect_bind(fn(_f, obj) { with_list_item_pair(obj, bind) }))
  match unbind {
    Some(unbind_fn) =>
      ignore(
        factory.connect_unbind(fn(_f, obj) {
          with_list_item_pair(obj, unbind_fn)
        }),
      )
    None => ()
  }
  match teardown {
    Some(teardown_fn) =>
      ignore(
        factory.connect_teardown(fn(_f, obj) {
          let list_item : ListItem = @LinuxRuntime.cast(obj).unwrap()
          match list_item.child() {
            Some(raw_child) =>
              match (@LinuxRuntime.cast(raw_child) : Widget?) {
                Some(widget) => teardown_fn(widget)
                None => ()
              }
            None => ()
          }
        }),
      )
    None => ()
  }
  { inner: factory, _phantom: None, }
}

///|
/// Borrow the underlying `Gtk.ListItemFactory` for use with `ListView` / `GridView`.
pub fn[Item, Widget] TypedListItemFactory::as_factory(
  self : TypedListItemFactory[Item, Widget],
) -> ListItemFactory {
  ignore(self._phantom)
  self.inner.as_gtk_list_item_factory()
}

///|
/// Create a stateless `@Gio.SimpleAction` named `name`, connect `on_activate`,
/// and add it to `self`.
pub fn Application::add_simple_action(
  self : Application,
  name : String,
  on_activate : () -> Unit,
) -> @Gio.SimpleAction {
  let act = @Gio.SimpleAction::new(name)
  ignore(act.connect_activate(fn(_a, _param) { on_activate() }))
  self.as_gio_action_map().add_action(act)
  act
}

///|
/// Bind a single keyboard accelerator `accel` to `detailed_action` (e.g. `"app.quit"`).
pub fn Application::set_shortcut(
  self : Application,
  detailed_action : String,
  accel : String,
) -> Unit {
  self.set_accels_for_action(detailed_action, [accel])
}

///|
#borrow(invoke, closure)
extern "C" fn c_gtk_widget_class_install_vfunc_void(
  klass_addr : UInt64,
  kind : Int32,
  invoke : FuncRef[((Widget) -> Unit, @LinuxRuntime.NullableHandle) -> Unit],
  closure : (Widget) -> Unit,
) -> Unit = "mbt_gtk_widget_class_install_void"

///|
#borrow(invoke, closure)
extern "C" fn c_gtk_widget_class_install_vfunc_size_allocate(
  klass_addr : UInt64,
  kind : Int32,
  invoke : FuncRef[
    (
      (Widget, Int32, Int32, Int32) -> Unit,
      @LinuxRuntime.NullableHandle,
      Int32,
      Int32,
      Int32,
    ) -> Unit,
  ],
  closure : (Widget, Int32, Int32, Int32) -> Unit,
) -> Unit = "mbt_gtk_widget_class_install_size_allocate"

///|
extern "C" fn c_gtk_measure_write(
  out4_addr : UInt64,
  min_v : Int32,
  nat_v : Int32,
  min_b : Int32,
  nat_b : Int32,
) -> Unit = "mbt_gtk_measure_write"

///|
#borrow(invoke, closure)
extern "C" fn c_gtk_widget_class_install_vfunc_measure(
  klass_addr : UInt64,
  kind : Int32,
  invoke : FuncRef[
    (
      (Widget, Orientation, Int32, UInt64) -> Unit,
      @LinuxRuntime.NullableHandle,
      Int32,
      Int32,
      UInt64,
    ) -> Unit,
  ],
  closure : (Widget, Orientation, Int32, UInt64) -> Unit,
) -> Unit = "mbt_gtk_widget_class_install_measure"

///|
#borrow(invoke, closure)
extern "C" fn c_gtk_widget_class_install_vfunc_focus(
  klass_addr : UInt64,
  kind : Int32,
  invoke : FuncRef[
    ((Widget, DirectionType) -> Bool, @LinuxRuntime.NullableHandle, Int32) -> Int32,
  ],
  closure : (Widget, DirectionType) -> Bool,
) -> Unit = "mbt_gtk_widget_class_install_focus"

///|
#borrow(invoke, closure)
extern "C" fn c_gtk_widget_class_install_vfunc_snapshot(
  klass_addr : UInt64,
  kind : Int32,
  invoke : FuncRef[
    (
      (Widget, Snapshot) -> Unit,
      @LinuxRuntime.NullableHandle,
      @LinuxRuntime.NullableHandle,
    ) -> Unit,
  ],
  closure : (Widget, Snapshot) -> Unit,
) -> Unit = "mbt_gtk_widget_class_install_snapshot"

///|
#borrow(invoke, closure)
extern "C" fn c_gtk_widget_class_install_vfunc_contains(
  klass_addr : UInt64,
  kind : Int32,
  invoke : FuncRef[
    (
      (Widget, Double, Double) -> Bool,
      @LinuxRuntime.NullableHandle,
      Double,
      Double,
    ) -> Int32,
  ],
  closure : (Widget, Double, Double) -> Bool,
) -> Unit = "mbt_gtk_widget_class_install_contains"

///|
#borrow(invoke, closure)
extern "C" fn c_gtk_accessible_range_install(
  iface_addr : UInt64,
  invoke : FuncRef[
    ((Widget, Double) -> Bool, @LinuxRuntime.NullableHandle, Double) -> Int32,
  ],
  closure : (Widget, Double) -> Bool,
) -> Unit = "mbt_gtk_accessible_range_iface_install"

///|
#borrow(invoke, closure)
extern "C" fn c_gdk_paintable_install_snapshot(
  iface_addr : UInt64,
  slot : Int32,
  invoke : FuncRef[
    (
      (@GObject.Object, @Gdk.Snapshot, Double, Double) -> Unit,
      @LinuxRuntime.NullableHandle,
      @LinuxRuntime.NullableHandle,
      Double,
      Double,
    ) -> Unit,
  ],
  closure : (@GObject.Object, @Gdk.Snapshot, Double, Double) -> Unit,
) -> Unit = "mbt_gdk_paintable_install_snapshot"

///|
#borrow(invoke, closure)
extern "C" fn c_gdk_paintable_install_current_image(
  iface_addr : UInt64,
  slot : Int32,
  invoke : FuncRef[
    ((@GObject.Object) -> @Gdk.Paintable, @LinuxRuntime.NullableHandle) -> @LinuxRuntime.GObjectHandle,
  ],
  closure : (@GObject.Object) -> @Gdk.Paintable,
) -> Unit = "mbt_gdk_paintable_install_current_image"

///|
#borrow(invoke, closure)
extern "C" fn c_gdk_paintable_install_flags(
  iface_addr : UInt64,
  slot : Int32,
  invoke : FuncRef[
    ((@GObject.Object) -> @Gdk.PaintableFlags, @LinuxRuntime.NullableHandle) -> UInt32,
  ],
  closure : (@GObject.Object) -> @Gdk.PaintableFlags,
) -> Unit = "mbt_gdk_paintable_install_flags"

///|
#borrow(invoke, closure)
extern "C" fn c_gdk_paintable_install_i32(
  iface_addr : UInt64,
  slot : Int32,
  invoke : FuncRef[
    ((@GObject.Object) -> Int32, @LinuxRuntime.NullableHandle) -> Int32,
  ],
  closure : (@GObject.Object) -> Int32,
) -> Unit = "mbt_gdk_paintable_install_i32"

///|
#borrow(invoke, closure)
extern "C" fn c_gdk_paintable_install_f64(
  iface_addr : UInt64,
  slot : Int32,
  invoke : FuncRef[
    ((@GObject.Object) -> Double, @LinuxRuntime.NullableHandle) -> Double,
  ],
  closure : (@GObject.Object) -> Double,
) -> Unit = "mbt_gdk_paintable_install_f64"

///|
#borrow(acc, keys, vals)
extern "C" fn c_gtk_accessible_update_values(
  acc : @LinuxRuntime.GObjectHandle,
  kind : Int32,
  keys : FixedArray[Int32],
  vals : FixedArray[@LinuxRuntime.BoxedHandle],
  count : Int32,
) -> Unit = "mbt_gtk_accessible_update_values"

///|
/// Ergonomic builder for custom `Gtk.Widget` subclasses (`LNX-01`), supporting
/// `GtkWidgetClass` vfuncs (`measure`, `size_allocate`, `snapshot`, `contains`,
/// `focus`, `realize`, `unrealize`, `map`, `unmap`) and GObject interfaces.
pub struct WidgetSubclassBuilder {
  priv inner : @LinuxRuntime.SubclassBuilder
  priv mut on_map : ((Widget) -> Unit)?
  priv mut on_unmap : ((Widget) -> Unit)?
  priv mut on_realize : ((Widget) -> Unit)?
  priv mut on_unrealize : ((Widget) -> Unit)?
  priv mut on_size_allocate : ((Widget, Int32, Int32, Int32) -> Unit)?
  priv mut on_measure : ((Widget, Orientation, Int32) -> (
    Int32,
    Int32,
    Int32,
    Int32,
  ))?
  priv mut on_focus : ((Widget, DirectionType) -> Bool)?
  priv mut on_snapshot : ((Widget, Snapshot) -> Unit)?
  priv mut on_contains : ((Widget, Double, Double) -> Bool)?
}

///|
/// Create a `WidgetSubclassBuilder` deriving from `parent_type` (default `Gtk.Widget`).
pub fn WidgetSubclassBuilder::new(
  name : String,
  parent_type~ : @LinuxRuntime.GType = Widget::static_gtype(),
) -> WidgetSubclassBuilder {
  {
    inner: @LinuxRuntime.SubclassBuilder::new(name, parent_type),
    on_map: None,
    on_unmap: None,
    on_realize: None,
    on_unrealize: None,
    on_size_allocate: None,
    on_measure: None,
    on_focus: None,
    on_snapshot: None,
    on_contains: None,
  }
}

///|
/// Start registering a custom `Gtk.Widget` subclass with `GtkWidgetClass` vfunc
/// overrides (`measure`, `size_allocate`, `snapshot`, `contains`, `focus`,
/// `realize`, `unrealize`, `map`, `unmap`).
pub fn Widget::custom_subclass(
  name : String,
  parent_type~ : @LinuxRuntime.GType = Widget::static_gtype(),
) -> WidgetSubclassBuilder {
  WidgetSubclassBuilder::new(name, parent_type~)
}

///|
/// Access the underlying `@LinuxRuntime.SubclassBuilder` to add properties,
/// signals, `init`, `dispose`, `finalize`, or custom interfaces.
pub fn WidgetSubclassBuilder::builder(
  self : WidgetSubclassBuilder,
) -> @LinuxRuntime.SubclassBuilder {
  self.inner
}

///|
pub fn WidgetSubclassBuilder::map(
  self : WidgetSubclassBuilder,
  f : (Widget) -> Unit,
) -> WidgetSubclassBuilder {
  self.on_map = Some(f)
  self
}

///|
pub fn WidgetSubclassBuilder::unmap(
  self : WidgetSubclassBuilder,
  f : (Widget) -> Unit,
) -> WidgetSubclassBuilder {
  self.on_unmap = Some(f)
  self
}

///|
pub fn WidgetSubclassBuilder::realize(
  self : WidgetSubclassBuilder,
  f : (Widget) -> Unit,
) -> WidgetSubclassBuilder {
  self.on_realize = Some(f)
  self
}

///|
pub fn WidgetSubclassBuilder::unrealize(
  self : WidgetSubclassBuilder,
  f : (Widget) -> Unit,
) -> WidgetSubclassBuilder {
  self.on_unrealize = Some(f)
  self
}

///|
pub fn WidgetSubclassBuilder::size_allocate(
  self : WidgetSubclassBuilder,
  f : (Widget, Int32, Int32, Int32) -> Unit,
) -> WidgetSubclassBuilder {
  self.on_size_allocate = Some(f)
  self
}

///|
/// Override `GtkWidgetClass::measure(widget, orientation, for_size) -> (min, nat, min_baseline, nat_baseline)`.
pub fn WidgetSubclassBuilder::measure(
  self : WidgetSubclassBuilder,
  f : (Widget, Orientation, Int32) -> (Int32, Int32, Int32, Int32),
) -> WidgetSubclassBuilder {
  self.on_measure = Some(f)
  self
}

///|
pub fn WidgetSubclassBuilder::focus(
  self : WidgetSubclassBuilder,
  f : (Widget, DirectionType) -> Bool,
) -> WidgetSubclassBuilder {
  self.on_focus = Some(f)
  self
}

///|
pub fn WidgetSubclassBuilder::snapshot(
  self : WidgetSubclassBuilder,
  f : (Widget, Snapshot) -> Unit,
) -> WidgetSubclassBuilder {
  self.on_snapshot = Some(f)
  self
}

///|
pub fn WidgetSubclassBuilder::contains(
  self : WidgetSubclassBuilder,
  f : (Widget, Double, Double) -> Bool,
) -> WidgetSubclassBuilder {
  self.on_contains = Some(f)
  self
}

///|
/// Implement `Gtk.AccessibleRange` (`set_current_value`) on this widget subclass.
pub fn WidgetSubclassBuilder::implement_accessible_range(
  self : WidgetSubclassBuilder,
  set_current_value : (Widget, Double) -> Bool,
) -> WidgetSubclassBuilder {
  let _ = self.inner.add_interface(AccessibleRange::static_gtype(), fn(
    iface_addr,
  ) {
    c_gtk_accessible_range_install(
      iface_addr,
      fn(g, w_raw, val) {
        let w = Widget::from_gobject(
          @LinuxRuntime.adopt_gobject(w_raw).unwrap(),
        )
        if g(w, val) {
          1
        } else {
          0
        }
      },
      set_current_value,
    )
  })
  self
}

///|
/// Implement `Gdk.Paintable` on any `SubclassBuilder` (`GObject` or `Gtk.Widget`).
pub fn implement_paintable(
  builder : @LinuxRuntime.SubclassBuilder,
  snapshot~ : (@GObject.Object, @Gdk.Snapshot, Double, Double) -> Unit,
  get_current_image? : (@GObject.Object) -> @Gdk.Paintable,
  get_flags? : (@GObject.Object) -> @Gdk.PaintableFlags,
  get_intrinsic_width? : (@GObject.Object) -> Int32,
  get_intrinsic_height? : (@GObject.Object) -> Int32,
  get_intrinsic_aspect_ratio? : (@GObject.Object) -> Double,
) -> Unit {
  let _ = builder.add_interface(@Gdk.Paintable::static_gtype(), fn(iface_addr) {
    c_gdk_paintable_install_snapshot(
      iface_addr,
      0,
      fn(g, obj_raw, snap_raw, w, h) {
        let obj = @GObject.Object::from_gobject(
          @LinuxRuntime.adopt_gobject(obj_raw).unwrap(),
        )
        let snap = @Gdk.Snapshot::from_gobject(
          @LinuxRuntime.adopt_gobject(snap_raw).unwrap(),
        )
        g(obj, snap, w, h)
      },
      snapshot,
    )
    match get_current_image {
      Some(cb) =>
        c_gdk_paintable_install_current_image(
          iface_addr,
          1,
          fn(g, obj_raw) {
            let obj = @GObject.Object::from_gobject(
              @LinuxRuntime.adopt_gobject(obj_raw).unwrap(),
            )
            g(obj).as_gobject()
          },
          cb,
        )
      None => ()
    }
    match get_flags {
      Some(cb) =>
        c_gdk_paintable_install_flags(
          iface_addr,
          2,
          fn(g, obj_raw) {
            let obj = @GObject.Object::from_gobject(
              @LinuxRuntime.adopt_gobject(obj_raw).unwrap(),
            )
            g(obj).raw
          },
          cb,
        )
      None => ()
    }
    match get_intrinsic_width {
      Some(cb) =>
        c_gdk_paintable_install_i32(
          iface_addr,
          3,
          fn(g, obj_raw) {
            let obj = @GObject.Object::from_gobject(
              @LinuxRuntime.adopt_gobject(obj_raw).unwrap(),
            )
            g(obj)
          },
          cb,
        )
      None => ()
    }
    match get_intrinsic_height {
      Some(cb) =>
        c_gdk_paintable_install_i32(
          iface_addr,
          4,
          fn(g, obj_raw) {
            let obj = @GObject.Object::from_gobject(
              @LinuxRuntime.adopt_gobject(obj_raw).unwrap(),
            )
            g(obj)
          },
          cb,
        )
      None => ()
    }
    match get_intrinsic_aspect_ratio {
      Some(cb) =>
        c_gdk_paintable_install_f64(
          iface_addr,
          5,
          fn(g, obj_raw) {
            let obj = @GObject.Object::from_gobject(
              @LinuxRuntime.adopt_gobject(obj_raw).unwrap(),
            )
            g(obj)
          },
          cb,
        )
      None => ()
    }
  })
}

///|
/// Register the `Gtk.Widget` subclass with GLib and return its `@LinuxRuntime.GType`.
pub fn WidgetSubclassBuilder::register(
  self : WidgetSubclassBuilder,
) -> @LinuxRuntime.GType {
  let map_cb = self.on_map
  let unmap_cb = self.on_unmap
  let realize_cb = self.on_realize
  let unrealize_cb = self.on_unrealize
  let alloc_cb = self.on_size_allocate
  let measure_cb = self.on_measure
  let focus_cb = self.on_focus
  let snap_cb = self.on_snapshot
  let contains_cb = self.on_contains
  let _ = self.inner.on_class_init(fn(klass_addr, _parent_addr) {
    match map_cb {
      Some(f) =>
        c_gtk_widget_class_install_vfunc_void(
          klass_addr,
          0,
          fn(g, w_raw) {
            g(Widget::from_gobject(@LinuxRuntime.adopt_gobject(w_raw).unwrap()))
          },
          f,
        )
      None => ()
    }
    match unmap_cb {
      Some(f) =>
        c_gtk_widget_class_install_vfunc_void(
          klass_addr,
          1,
          fn(g, w_raw) {
            g(Widget::from_gobject(@LinuxRuntime.adopt_gobject(w_raw).unwrap()))
          },
          f,
        )
      None => ()
    }
    match realize_cb {
      Some(f) =>
        c_gtk_widget_class_install_vfunc_void(
          klass_addr,
          2,
          fn(g, w_raw) {
            g(Widget::from_gobject(@LinuxRuntime.adopt_gobject(w_raw).unwrap()))
          },
          f,
        )
      None => ()
    }
    match unrealize_cb {
      Some(f) =>
        c_gtk_widget_class_install_vfunc_void(
          klass_addr,
          3,
          fn(g, w_raw) {
            g(Widget::from_gobject(@LinuxRuntime.adopt_gobject(w_raw).unwrap()))
          },
          f,
        )
      None => ()
    }
    match alloc_cb {
      Some(f) =>
        c_gtk_widget_class_install_vfunc_size_allocate(
          klass_addr,
          4,
          fn(g, w_raw, w, h, baseline) {
            g(
              Widget::from_gobject(@LinuxRuntime.adopt_gobject(w_raw).unwrap()),
              w,
              h,
              baseline,
            )
          },
          f,
        )
      None => ()
    }
    match measure_cb {
      Some(f) => {
        let wrapped = fn(
          w : Widget,
          orient : Orientation,
          for_size : Int32,
          out4_addr : UInt64,
        ) {
          let (min_v, nat_v, min_b, nat_b) = f(w, orient, for_size)
          c_gtk_measure_write(out4_addr, min_v, nat_v, min_b, nat_b)
        }
        c_gtk_widget_class_install_vfunc_measure(
          klass_addr,
          5,
          fn(g, w_raw, orient_raw, for_size, out4_addr) {
            g(
              Widget::from_gobject(@LinuxRuntime.adopt_gobject(w_raw).unwrap()),
              Orientation::from_raw(orient_raw),
              for_size,
              out4_addr,
            )
          },
          wrapped,
        )
      }
      None => ()
    }
    match focus_cb {
      Some(f) =>
        c_gtk_widget_class_install_vfunc_focus(
          klass_addr,
          6,
          fn(g, w_raw, dir_raw) {
            let w = Widget::from_gobject(
              @LinuxRuntime.adopt_gobject(w_raw).unwrap(),
            )
            if g(w, DirectionType::from_raw(dir_raw)) {
              1
            } else {
              0
            }
          },
          f,
        )
      None => ()
    }
    match snap_cb {
      Some(f) =>
        c_gtk_widget_class_install_vfunc_snapshot(
          klass_addr,
          7,
          fn(g, w_raw, snap_raw) {
            g(
              Widget::from_gobject(@LinuxRuntime.adopt_gobject(w_raw).unwrap()),
              Snapshot::from_gobject(
                @LinuxRuntime.adopt_gobject(snap_raw).unwrap(),
              ),
            )
          },
          f,
        )
      None => ()
    }
    match contains_cb {
      Some(f) =>
        c_gtk_widget_class_install_vfunc_contains(
          klass_addr,
          8,
          fn(g, w_raw, x, y) {
            let w = Widget::from_gobject(
              @LinuxRuntime.adopt_gobject(w_raw).unwrap(),
            )
            if g(w, x, y) {
              1
            } else {
              0
            }
          },
          f,
        )
      None => ()
    }
  })
  self.inner.register()
}

///|
/// Update accessible properties on `self` (`gtk_accessible_update_property_value`).
pub fn Accessible::update_property(
  self : Accessible,
  updates : ArrayView[(AccessibleProperty, @GObject.Value)],
) -> Unit {
  if updates.is_empty() {
    return
  }
  let h = self.as_gobject()
  let keys = FixedArray::makei(updates.length(), fn(i) { updates[i].0.to_raw() })
  let vals = FixedArray::makei(updates.length(), fn(i) {
    updates[i].1.as_boxed()
  })
  c_gtk_accessible_update_values(h, 0, keys, vals, updates.length())
  @LinuxRuntime.keep_alive_gobject(h)
  for pair in updates {
    @LinuxRuntime.keep_alive_boxed(pair.1.as_boxed())
  }
}

///|
/// Update accessible states on `self` (`gtk_accessible_update_state_value`).
pub fn Accessible::update_state(
  self : Accessible,
  updates : ArrayView[(AccessibleState, @GObject.Value)],
) -> Unit {
  if updates.is_empty() {
    return
  }
  let h = self.as_gobject()
  let keys = FixedArray::makei(updates.length(), fn(i) { updates[i].0.to_raw() })
  let vals = FixedArray::makei(updates.length(), fn(i) {
    updates[i].1.as_boxed()
  })
  c_gtk_accessible_update_values(h, 1, keys, vals, updates.length())
  @LinuxRuntime.keep_alive_gobject(h)
  for pair in updates {
    @LinuxRuntime.keep_alive_boxed(pair.1.as_boxed())
  }
}

///|
/// Update accessible relations on `self` (`gtk_accessible_update_relation_value`).
pub fn Accessible::update_relation(
  self : Accessible,
  updates : ArrayView[(AccessibleRelation, @GObject.Value)],
) -> Unit {
  if updates.is_empty() {
    return
  }
  let h = self.as_gobject()
  let keys = FixedArray::makei(updates.length(), fn(i) { updates[i].0.to_raw() })
  let vals = FixedArray::makei(updates.length(), fn(i) {
    updates[i].1.as_boxed()
  })
  c_gtk_accessible_update_values(h, 2, keys, vals, updates.length())
  @LinuxRuntime.keep_alive_gobject(h)
  for pair in updates {
    @LinuxRuntime.keep_alive_boxed(pair.1.as_boxed())
  }
}

///|
/// Set `GTK_ACCESSIBLE_PROPERTY_LABEL` on any `IsAccessible` widget or object.
pub fn[T : IsAccessible] Accessible::set_accessibility_label(
  self : T,
  label : String,
) -> Unit {
  self
  .as_gtk_accessible()
  .update_property([
    (AccessibleProperty::Label, @GObject.Value::from_string(Some(label))),
  ])
}

///|
/// Return whether `gtk-application-prefer-dark-theme` is enabled on `self`.
pub fn Settings::is_dark_mode(self : Settings) -> Bool {
  @LinuxRuntime.get_property_bool(self, "gtk-application-prefer-dark-theme")
}

///|
/// Return whether reduced motion is enabled (`!gtk-enable-animations`).
pub fn Settings::is_reduce_motion_enabled(self : Settings) -> Bool {
  !@LinuxRuntime.get_property_bool(self, "gtk-enable-animations")
}

///|
/// Subscribe to `notify::gtk-application-prefer-dark-theme` on `self`, passing
/// the new `is_dark_mode()` value to `f`.
pub fn Settings::on_dark_mode_changed(
  self : Settings,
  f : (Bool) -> Unit,
) -> @LinuxRuntime.Subscription {
  @LinuxRuntime.connect_notify_weak(
    self,
    "gtk-application-prefer-dark-theme",
    self,
    fn(s) { f(s.is_dark_mode()) },
  ).to_subscription(self)
}

///|
/// Return the full UTF-8 text of `self`'s buffer (start to end).
pub fn TextView::text(self : TextView) -> String {
  let buf = self.buffer()
  let (start_it, end_it) = buf.bounds()
  buf.get_text(start_it, end_it, true)
}

///|
/// Replace the full content of `self`'s buffer with `text`.
pub fn TextView::set_text(self : TextView, text : String) -> Unit {
  self.buffer().set_text(text, -1)
}

///|
/// Subscribe to `"changed"` on `self`'s buffer, passing the updated full text
/// to `handler`. Returns a disposable `@LinuxRuntime.Subscription`.
pub fn TextView::on_changed(
  self : TextView,
  handler : (String) -> Unit,
) -> @LinuxRuntime.Subscription {
  let buf = self.buffer()
  buf
  .connect_changed(fn(b) {
    let (start_it, end_it) = b.bounds()
    handler(b.get_text(start_it, end_it, true))
  })
  .bind_lifetime(buf, self)
  .to_subscription(buf)
}

///|
/// Return character offsets `(start, end)` if `self`'s buffer has an active
/// selection, or `None` when only the cursor is positioned.
pub fn TextView::selection_bounds(self : TextView) -> (Int32, Int32)? {
  match self.buffer().selection_bounds() {
    Some((start_it, end_it)) => Some((start_it.offset(), end_it.offset()))
    None => None
  }
}

///|
/// Select the character range `[start, end)` in `self`'s buffer (or place the
/// cursor when `start == end`), clamping offsets to `[0, char_count]`.
pub fn TextView::select_range(
  self : TextView,
  start : Int32,
  end : Int32,
) -> Unit {
  let buf = self.buffer()
  let char_count = buf.char_count()
  let clamp = fn(pos : Int32) -> Int32 {
    if pos < 0 {
      0
    } else if pos > char_count {
      char_count
    } else {
      pos
    }
  }
  let start_it = buf.get_iter_at_offset(clamp(start))
  let end_it = buf.get_iter_at_offset(clamp(end))
  buf.select_range(start_it, end_it)
}

///|
fn is_file_dialog_cancel_error(err : @LinuxRuntime.GError) -> Bool {
  if err.is_cancelled() {
    return true
  }
  err.quark() == DialogError::quark() &&
  (
    err.code() == DialogError::Cancelled.to_raw() ||
    err.code() == DialogError::Dismissed.to_raw()
  )
}

///|
async fn run_file_dialog_opt_async(
  cancellable : &@Gio.IsCancellable?,
  op : async () -> @Gio.File raise @LinuxRuntime.GError,
) -> @Gio.File? raise @LinuxRuntime.GError {
  match cancellable {
    Some(c) => if c.is_cancelled() { return None }
    None => ()
  }
  Some(op()) catch {
    err => if is_file_dialog_cancel_error(err) { None } else { raise err }
  }
}

///|
/// Open a file via `FileDialog::open_async`, returning `None` when the dialog
/// is cancelled or dismissed (`G_IO_ERROR_CANCELLED`,
/// `GTK_DIALOG_ERROR_CANCELLED`, or `GTK_DIALOG_ERROR_DISMISSED`) instead of
/// raising `@LinuxRuntime.GError`. Other errors are re-raised.
pub async fn FileDialog::open_file_opt_async(
  self : FileDialog,
  parent : &IsWindow?,
  cancellable? : &@Gio.IsCancellable,
) -> @Gio.File? raise @LinuxRuntime.GError {
  run_file_dialog_opt_async(cancellable, async fn() -> @Gio.File raise @LinuxRuntime.GError {
    match cancellable {
      Some(c) => self.open_async(parent, cancellable=c)
      None => self.open_async(parent)
    }
  })
}

///|
/// Save a file via `FileDialog::save_async`, returning `None` when the dialog
/// is cancelled or dismissed (`G_IO_ERROR_CANCELLED`,
/// `GTK_DIALOG_ERROR_CANCELLED`, or `GTK_DIALOG_ERROR_DISMISSED`) instead of
/// raising `@LinuxRuntime.GError`. Other errors are re-raised.
pub async fn FileDialog::save_file_opt_async(
  self : FileDialog,
  parent : &IsWindow?,
  cancellable? : &@Gio.IsCancellable,
) -> @Gio.File? raise @LinuxRuntime.GError {
  run_file_dialog_opt_async(cancellable, async fn() -> @Gio.File raise @LinuxRuntime.GError {
    match cancellable {
      Some(c) => self.save_async(parent, cancellable=c)
      None => self.save_async(parent)
    }
  })
}
