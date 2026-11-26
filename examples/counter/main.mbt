///|
/// GTK 4 counter: window + label + button, written in the cross-platform
/// habit shapes (API_CONSISTENCY.md §3.1/§3.4): `@Gtk.run_app`,
/// `Button::on_click -> Subscription`, positional `T?` for `set_child`.
///
/// Run interactively on a Linux desktop:
///   moon run examples/counter --target native
///
/// Headless (CI / Xvfb): clicks the button twice programmatically, checks the
/// label and exits 0:
///   xvfb-run -a moon run examples/counter --target native -- --smoke
fn main {
  let smoke = @env.args().contains("--smoke")
  let count : Ref[Int32] = { val: 0, }
  let final_label : Ref[String] = { val: "", }
  @Gtk.run_app("org.opraying.linux.counter", on_activate=fn(app) {
    let win = @Gtk.ApplicationWindow::new(app)
    win.set_title("MoonBit GTK 4 Counter")
    win.set_default_size(360, 220)
    win.set_titlebar(Some(@Gtk.HeaderBar::new()))
    let vbox = @Gtk.Box::new(@Gtk.Orientation::Vertical, 12)
    vbox.set_margin_top(24)
    vbox.set_margin_bottom(24)
    vbox.set_margin_start(24)
    vbox.set_margin_end(24)
    vbox.set_halign(@Gtk.Align::Center)
    vbox.set_valign(@Gtk.Align::Center)
    let label = @Gtk.Label::new("Count: 0")
    let button = @Gtk.Button::new_with_label("Increment")
    let _sub = button.on_click(fn(_b) {
      count.val += 1
      label.set_label("Count: \{count.val}")
    })
    vbox.append(label)
    vbox.append(button)
    win.set_child(Some(vbox))
    win.present()
    if smoke {
      @LinuxRuntime.emit_void(button, "clicked")
      @LinuxRuntime.emit_void(button, "clicked")
      final_label.val = label.label()
      let _ = @LinuxRuntime.on_timeout(
        1,
        fn() {
          win.close()
          app.quit()
        },
        once=true,
      )
    }
  })
  if smoke {
    if final_label.val != "Count: 2" || count.val != 2 {
      abort("counter smoke failed: label=\{final_label.val} count=\{count.val}")
    }
    println("counter smoke: ok (\{final_label.val})")
  }
}
