///|
/// The cross-platform habit snippets (API_CONSISTENCY.md §3, README "Habits")
/// kept compiling by the whole-module check. `--run` opens the window.

///|
/// §3.1 Create a window and show text.
fn hello_window() -> Unit {
  @Gtk.run_app("org.example.Hello", on_activate=fn(app) {
    let win = @Gtk.ApplicationWindow::new(app)
    win.set_title("Hello")
    win.set_child(Some(@Gtk.Label::new("Hello from MoonBit")))
    win.present()
  })
}

///|
/// §3.2 HTTP GET (bytes).
async fn fetch(url : String) -> Bytes raise @LinuxRuntime.GError {
  @Soup.Session::new().send_and_read_async(
    @Soup.Message::new("GET", url).unwrap(),
  )
}

///|
/// §3.3 Async with a timeout: raises a GError with `is_timeout()`.
async fn fetch_with_timeout(url : String) -> Bytes {
  @LinuxRuntime.with_timeout(5000, async fn() { fetch(url) })
}

///|
/// §3.4 Handle a button click.
fn counter_row(count : Ref[Int32]) -> @Gtk.Box {
  let row = @Gtk.Box::new(@Gtk.Orientation::Horizontal, 8)
  let label = @Gtk.Label::new("Count: 0")
  let button = @Gtk.Button::new_with_label("Increment")
  let _sub = button.on_click(fn(_b) {
    count.val += 1
    label.set_label("Count: \{count.val}")
  })
  row.append(label)
  row.append(button)
  row
}

///|
/// §3.5 Read a file.
async fn read_file(path : String) -> Bytes raise @LinuxRuntime.GError {
  @Gio.File::new_for_path(path).load_contents_async()
}

///|
/// §3.6 Subclass a platform type.
fn register_counter_type() -> @LinuxRuntime.GType {
  @LinuxRuntime.SubclassBuilder::new(
    "AppCounter",
    @GObject.Object::static_gtype(),
  )
  .add_int_property("count", 0, 1_000_000)
  .on_init(fn(_obj) {  })
  .register()
}

///|
/// Error habit: classify, don't string-match.
fn describe(e : @LinuxRuntime.GError) -> String {
  if e.is_cancelled() {
    "cancelled"
  } else if e.is_timeout() {
    "timed out"
  } else if e.is_unavailable() {
    "unavailable"
  } else {
    "\{e.domain()} (\{e.code()}): \{e.message()}"
  }
}

///|
fn main {
  if @env.args().contains("--run") {
    let _ = register_counter_type()
    let _ = counter_row({ val: 0, })
    hello_window()
  }
  ignore(describe)
  ignore(fetch_with_timeout)
  ignore(read_file)
}
