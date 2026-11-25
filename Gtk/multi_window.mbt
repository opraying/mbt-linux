///|
/// - **Overlay**: builder-values
///
/// Multi-window and multi-monitor ergonomic helpers for `Gtk::Window` and
/// `Gtk::ApplicationWindow` (never overwritten by `LinuxTools`).

///|
/// Create and configure a secondary `Gtk.Window` (tool window, inspector,
/// dialog, or auxiliary document window) with common properties in one call.
pub fn Window::new_secondary(
  parent? : &IsWindow,
  application? : &IsApplication,
  title? : String,
  width? : Int = -1,
  height? : Int = -1,
  modal? : Bool = false,
  destroy_with_parent? : Bool = true,
  resizable? : Bool = true,
  hide_on_close? : Bool = false,
  decorated? : Bool = true,
  child? : &IsWidget,
) -> Window {
  let win = Window::new()
  match application {
    Some(app) => win.set_application(Some(app))
    None =>
      match parent {
        Some(p) =>
          match p.as_gtk_window().application() {
            Some(papp) => win.set_application(Some(papp))
            None => ()
          }
        None => ()
      }
  }
  match parent {
    Some(p) => {
      win.set_transient_for(Some(p))
      win.set_destroy_with_parent(destroy_with_parent)
    }
    None => ()
  }
  win.set_modal(modal)
  win.set_resizable(resizable)
  win.set_hide_on_close(hide_on_close)
  win.set_decorated(decorated)
  match title {
    Some(t) => win.set_title(t)
    None => ()
  }
  if width > 0 && height > 0 {
    win.set_default_size(width, height)
  }
  match child {
    Some(c) => win.set_child(Some(c))
    None => ()
  }
  win
}

///|
/// Create a secondary `Gtk.Window` parented (`transient_for`) to `self`,
/// inheriting `self.application()` when attached, and optionally presenting it.
pub fn Window::open_secondary(
  self : Window,
  title? : String,
  width? : Int = -1,
  height? : Int = -1,
  modal? : Bool = false,
  destroy_with_parent? : Bool = true,
  resizable? : Bool = true,
  hide_on_close? : Bool = false,
  decorated? : Bool = true,
  child? : &IsWidget,
  present? : Bool = true,
) -> Window {
  let win = Window::new_secondary(
    parent=self,
    title?,
    width~,
    height~,
    modal~,
    destroy_with_parent~,
    resizable~,
    hide_on_close~,
    decorated~,
    child?,
  )
  if present {
    win.present()
  }
  win
}

///|
/// Create a secondary `Gtk.Window` parented to `self` (`ApplicationWindow`).
/// See `Window::open_secondary`.
pub fn ApplicationWindow::open_secondary(
  self : ApplicationWindow,
  title? : String,
  width? : Int = -1,
  height? : Int = -1,
  modal? : Bool = false,
  destroy_with_parent? : Bool = true,
  resizable? : Bool = true,
  hide_on_close? : Bool = false,
  decorated? : Bool = true,
  child? : &IsWidget,
  present? : Bool = true,
) -> Window {
  self
    .as_gtk_window()
    .open_secondary(
      title?,
      width~,
      height~,
      modal~,
      destroy_with_parent~,
      resizable~,
      hide_on_close~,
      decorated~,
      child?,
      present~,
    )
}

///|
/// Return the `@Gdk.Monitor` currently containing `self`'s realized surface,
/// or `None` if `self` is not yet realized or its surface has no monitor.
pub fn Window::current_monitor(self : Window) -> @Gdk.Monitor? {
  match self.surface() {
    Some(surf) => self.display().get_monitor_at_surface(surf)
    None => None
  }
}

///|
/// Return the `@Gdk.Monitor` containing `self`, falling back to the display's
/// primary monitor when `self` is not yet realized.
pub fn Window::monitor_or_primary(self : Window) -> @Gdk.Monitor? {
  match self.current_monitor() {
    Some(m) => Some(m)
    None => self.display().primary_monitor()
  }
}

///|
/// Return `@Gdk.MonitorInfo` (geometry + `scale_factor` + `scale`) for the
/// monitor containing `self`, or `None` if unavailable.
pub fn Window::current_monitor_info(self : Window) -> @Gdk.MonitorInfo? {
  self.current_monitor().map(fn(m) { m.info() })
}

///|
/// Return `@Gdk.Monitor` containing `self` (`ApplicationWindow`).
pub fn ApplicationWindow::current_monitor(
  self : ApplicationWindow,
) -> @Gdk.Monitor? {
  self.as_gtk_window().current_monitor()
}

///|
/// Return `@Gdk.MonitorInfo` for the monitor containing `self`
/// (`ApplicationWindow`).
pub fn ApplicationWindow::current_monitor_info(
  self : ApplicationWindow,
) -> @Gdk.MonitorInfo? {
  self.as_gtk_window().current_monitor_info()
}

///|
/// Return all currently existing `Gtk.Window` toplevels cast from
/// `Window::list_toplevels()`.
pub fn Window::list_open_windows() -> Array[Window] {
  let widgets = Window::list_toplevels()
  let out : Array[Window] = Array(capacity=widgets.length())
  for w in widgets {
    match Window::cast(w) {
      Some(win) => out.push(win)
      None => ()
    }
  }
  out
}
