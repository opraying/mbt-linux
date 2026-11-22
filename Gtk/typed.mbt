///|
/// Hand-written Typed helpers for `Gtk` (never overwritten by `LinuxTools`).

///|
/// Run the GTK application's main loop (`g_application_run(app, 0, NULL)`).
pub fn Application::run(self : Application) -> Int {
  @LinuxRuntime.application_run(self)
}

///|
/// Connect an `"activate"` handler receiving the concrete `Gtk.Application`
/// without capturing `self` (preventing reference cycles).
pub fn Application::on_activate(
  self : Application,
  f : (Application) -> Unit,
) -> @LinuxRuntime.SignalHandlerId {
  self.connect_activate(fn(gio_app) {
    let app : Application = @LinuxRuntime.cast(gio_app).unwrap()
    f(app)
  })
}

///|
/// Create a `GtkStringList` populated with `strings` (`Array[String]` -> `GStrv`).
pub fn StringList::from_array(strings : Array[String]) -> StringList {
  StringList::new(strings~)
}

///|
/// Number of strings in `self`.
pub fn StringList::length(self : StringList) -> Int {
  self.get_n_items().reinterpret_as_int()
}

///|
/// `true` when `self` has no strings.
pub fn StringList::is_empty(self : StringList) -> Bool {
  self.get_n_items() == 0U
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
  let n = self.get_n_items()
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
  match (list_item.get_item(), list_item.get_child()) {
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
      list_item.set_child(child=setup())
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
          match list_item.get_child() {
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
