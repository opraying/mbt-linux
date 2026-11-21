///|
/// Hand-written Typed helpers for `Gtk` (never overwritten by `GtkTools`).

///|
/// Run the GTK application's main loop (`g_application_run(app, 0, NULL)`).
pub fn Application::run(self : Application) -> Int {
  @GtkRuntime.application_run(self)
}

///|
/// Connect an `"activate"` handler receiving the concrete `Gtk.Application`
/// without capturing `self` (preventing reference cycles).
pub fn Application::on_activate(
  self : Application,
  f : (Application) -> Unit,
) -> @GtkRuntime.SignalHandlerId {
  self.connect_activate(fn(gio_app) {
    let app : Application = @GtkRuntime.cast(gio_app).unwrap()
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
/// `Iter` over the strings in `self`.
pub fn StringList::iter(self : StringList) -> Iter[String] {
  let n = self.get_n_items()
  let out : Array[String] = Array(capacity=n.reinterpret_as_int())
  for i = 0U; i < n; i = i + 1U {
    match self.get_string(i) {
      Some(s) => out.push(s)
      None => ()
    }
  }
  out.iter()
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
