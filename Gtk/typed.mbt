///|
/// Hand-written Typed helpers for `Gtk` (never overwritten by `LinuxTools`).

///|
/// Run the GTK application's main loop (`g_application_run(app, 0, NULL)`).
pub fn Application::run(self : Application) -> Int {
  @LinuxRuntime.application_run(self)
}

///|
/// Run a GTK application (API_CONSISTENCY.md D2): create `Gtk.Application`
/// with `app_id`, call `on_activate(app)` on every `"activate"`, run the main
/// loop and exit the process with its status when it is non-zero.
///
/// ```moonbit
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
  flags? : @Gio.ApplicationFlags = @Gio.ApplicationFlags::empty(),
) -> Unit {
  let app = Application::new(app_id, flags~)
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
  flags? : @Gio.ApplicationFlags = @Gio.ApplicationFlags::empty(),
) -> Unit {
  Application::new(app_id, flags~).run_async(on_activate)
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
/// Create a `GtkStringList` populated with `strings` (`Array[String]` -> `GStrv`).
pub fn StringList::from_array(strings : Array[String]) -> StringList {
  StringList::new(Some(strings))
}

///|
/// Number of strings in `self`.
pub fn StringList::length(self : StringList) -> Int {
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
pub fn StringList::at(self : StringList, index : Int) -> String? {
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
  index : Int,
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
  Iter::new(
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
  priority? : UInt = STYLE_PROVIDER_PRIORITY_APPLICATION.reinterpret_as_uint(),
) -> Unit {
  StyleContext::add_provider_for_display(display, provider, priority)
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
pub fn[Item : @LinuxRuntime.GObjectClass, Widget : IsWidget + @LinuxRuntime.GObjectClass] TypedListItemFactory::new(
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
  ignore(
    factory.connect_bind(fn(_f, obj) { with_list_item_pair(obj, bind) }),
  )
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
  { inner: factory, _phantom: None }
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