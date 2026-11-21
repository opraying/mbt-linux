///|
/// Hand-written Typed helpers for `Gio` (never overwritten by `GtkTools`).

///|
/// Run the application's main loop (`g_application_run(app, 0, NULL)`).
pub fn Application::run(self : Application) -> Int {
  @GtkRuntime.application_run(self)
}

///|
/// Number of items in `self`.
pub fn ListModel::length(self : ListModel) -> Int {
  self.get_n_items().reinterpret_as_int()
}

///|
/// `true` when `self` has no items.
pub fn ListModel::is_empty(self : ListModel) -> Bool {
  self.get_n_items() == 0U
}

///|
/// Index an item (`model[i]`) safely; returns `None` when out of bounds.
#alias("_[_]")
pub fn ListModel::at(self : ListModel, index : Int) -> @GObject.Object? {
  if index < 0 {
    None
  } else {
    self.get_object(index.reinterpret_as_uint())
  }
}

///|
/// `Iter` over items of `self`.
pub fn ListModel::iter(self : ListModel) -> Iter[@GObject.Object] {
  let n = self.get_n_items()
  let out : Array[@GObject.Object] = Array(capacity=n.reinterpret_as_int())
  for i = 0U; i < n; i = i + 1U {
    match self.get_object(i) {
      Some(obj) => out.push(obj)
      None => ()
    }
  }
  out.iter()
}

///|
/// Number of items in `self`.
pub fn ListStore::length(self : ListStore) -> Int {
  self.as_gio_list_model().length()
}

///|
/// `true` when `self` has no items.
pub fn ListStore::is_empty(self : ListStore) -> Bool {
  self.as_gio_list_model().is_empty()
}

///|
/// Index an item (`store[i]`) safely; returns `None` when out of bounds.
#alias("_[_]")
pub fn ListStore::at(self : ListStore, index : Int) -> @GObject.Object? {
  self.as_gio_list_model().at(index)
}

///|
/// Lazy `Iter` over items of `self`.
pub fn ListStore::iter(self : ListStore) -> Iter[@GObject.Object] {
  self.as_gio_list_model().iter()
}
