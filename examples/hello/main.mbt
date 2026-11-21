///|
/// Headless smoke example using GLib, GObject, and Gio (runs without a display).
fn main {
  println("GLib=\{@GLib.MAJOR_VERSION}.\{@GLib.MINOR_VERSION}.\{@GLib.MICRO_VERSION}")

  let tz = @GLib.TimeZone::new_utc()
  let dt = @GLib.DateTime::new_from_iso8601("2026-11-21T12:00:00Z", default_tz=tz).unwrap()
  println("DateTime=\{dt.format_iso8601().unwrap()}")

  let kf = @GLib.KeyFile::new()
  let ini = "[opraying]\nplatform=linux\ntoolkit=gtk4\n"
  let toolkit = try {
    ignore(kf.load_from_data(ini, ini.length().to_uint64(), @GLib.KeyFileFlags::none()))
    kf.get_string("opraying", "toolkit")
  } catch {
    e => abort("KeyFile error: \{e}")
  }
  println("KeyFile toolkit=\{toolkit}")

  let store = @Gio.ListStore::new(@GObject.Object::static_gtype())
  let action = @Gio.SimpleAction::new("ping")
  let fired : Ref[Int] = { val: 0 }
  let _ = action.connect_activate(fn(_a, _v) { fired.val += 1 })
  store.append(action)
  action.activate()
  println("ListStore n=\{store.get_n_items()} fired=\{fired.val}")

  let loop_ = @GLib.MainLoop::new(None, false)
  let _ = @GtkRuntime.timeout_add_once(5U, fn() { loop_.quit() })
  loop_.run()
  println("hello: ok")
}
