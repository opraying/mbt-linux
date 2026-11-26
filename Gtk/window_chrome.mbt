///|
/// - **Overlay**: higher-order
///
/// Hand-written chromeless / custom window chrome helpers for `Gtk::Window`,
/// `Gtk::ApplicationWindow`, and `Gtk::WindowHandle` (never overwritten by
/// `LinuxTools`).

///|
/// Configure `self` for chromeless or custom-titlebar presentation.
///
/// - When `decorated=false` (the default): disables window decorations
///   (`set_decorated(false)`) and clears any custom titlebar (`set_titlebar(None)`).
/// - When `decorated=true`: enables client-side decorations (preserving resize
///   borders/shadows) and installs `titlebar` if provided, or a hidden
///   zero-size titlebar placeholder so GTK 4 omits the default header bar.
pub fn Window::configure_chromeless(
  self : Window,
  decorated~ : Bool = false,
  titlebar? : &IsWidget,
) -> Unit {
  self.set_decorated(decorated)
  match titlebar {
    Some(tb) => self.set_titlebar(Some(tb))
    None =>
      if decorated {
        let placeholder = Box::new(Orientation::Horizontal, 0)
        placeholder.set_visible(false)
        self.set_titlebar(Some(placeholder))
      } else {
        self.set_titlebar(None)
      }
  }
}

///|
/// Configure `self` (`ApplicationWindow`) for chromeless or custom-titlebar
/// presentation. See `Window::configure_chromeless`.
pub fn ApplicationWindow::configure_chromeless(
  self : ApplicationWindow,
  decorated~ : Bool = false,
  titlebar? : &IsWidget,
) -> Unit {
  match titlebar {
    Some(tb) =>
      self.as_gtk_window().configure_chromeless(decorated~, titlebar=tb)
    None => self.as_gtk_window().configure_chromeless(decorated~)
  }
}

///|
/// Toggle the maximized state of `self` (`unmaximize()` if maximized, else
/// `maximize()`).
pub fn Window::toggle_maximize(self : Window) -> Unit {
  if self.is_maximized() {
    self.unmaximize()
  } else {
    self.maximize()
  }
}

///|
/// Toggle the maximized state of `self` (`ApplicationWindow`).
pub fn ApplicationWindow::toggle_maximize(self : ApplicationWindow) -> Unit {
  self.as_gtk_window().toggle_maximize()
}

///|
/// Return the underlying `@Gdk.Toplevel` surface of `self`, if realized as a
/// toplevel surface.
pub fn Window::toplevel(self : Window) -> @Gdk.Toplevel? {
  match self.surface() {
    Some(surface) => @Gdk.Toplevel::cast(surface)
    None => None
  }
}

///|
/// Return the underlying `@Gdk.Toplevel` surface of `self` (`ApplicationWindow`).
pub fn ApplicationWindow::toplevel(self : ApplicationWindow) -> @Gdk.Toplevel? {
  self.as_gtk_window().toplevel()
}

///|
/// Start an interactive window move drag on `self`'s `@Gdk.Toplevel` surface
/// using `Gdk.Toplevel::begin_move`. Returns `false` if `self` has no
/// realized `@Gdk.Toplevel` surface.
pub fn Window::begin_move_drag(
  self : Window,
  device : &@Gdk.IsDevice,
  button : Int32,
  x : Double,
  y : Double,
  timestamp : UInt32,
) -> Bool {
  match self.toplevel() {
    Some(tl) => {
      tl.begin_move(device, button, x, y, timestamp)
      true
    }
    None => false
  }
}

///|
/// Wrap `child` in a new `Gtk.WindowHandle` so dragging the non-interactive
/// regions of `child` moves the enclosing window (with GTK 4 native double-click
/// maximize and titlebar menu behavior).
pub fn WindowHandle::wrap(child : &IsWidget) -> WindowHandle {
  let handle = WindowHandle::new()
  handle.set_child(Some(child))
  handle
}

///|
/// Attach a primary-button press gesture to `widget` that initiates an
/// interactive window move on `self` via `@Gdk.Toplevel::begin_move`.
/// Returns a disposable `@LinuxRuntime.Subscription` and also disconnects
/// automatically when `widget` is disposed.
pub fn Window::attach_move_drag(
  self : Window,
  widget : &IsWidget,
) -> @LinuxRuntime.Subscription {
  let gesture = GestureClick::new()
  gesture.set_button(1U)
  let weak_win = @LinuxRuntime.WeakRef::new(self)
  let weak_widget = @LinuxRuntime.WeakRef::new(widget.as_gtk_widget())
  let sid = gesture
    .connect_pressed(fn(g, n_press, x, y) {
      if n_press != 1 {
        return
      }
      match (weak_win.get(), weak_widget.get(), g.current_event_device()) {
        (Some(win), Some(w), Some(dev)) => {
          let (sx, sy) = match
            w.compute_point(
              win,
              @Graphene.Point::new(
                x=Float::from_double(x),
                y=Float::from_double(y),
              ),
            ) {
            Some(pt) => {
              let (tx, ty) = win.surface_transform()
              (pt.x().to_double() + tx, pt.y().to_double() + ty)
            }
            None => (x, y)
          }
          ignore(win.begin_move_drag(dev, 1, sx, sy, g.current_event_time()))
        }
        _ => ()
      }
    })
    .bind_lifetime(gesture, widget)
  widget_controller_subscription(widget.as_gtk_widget(), gesture, sid)
}
