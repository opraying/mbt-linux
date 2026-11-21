///|
/// Idiomatic GTK 4 desktop counter app.
///
/// Run interactively on a Linux desktop:
///   moon run examples/counter --target native
///
/// Run headless under Xvfb CI (activates, clicks the button, verifies label, quits):
///   xvfb-run -a moon run examples/counter --target native -- --smoke
fn main {
  let mut smoke = false
  for a in @env.args() {
    if a == "--smoke" {
      smoke = true
    }
  }

  let app = @Gtk.Application::new(
    Some("org.opraying.linux.counter"),
    @Gio.ApplicationFlags::default_flags(),
  )
  let count : Ref[Int] = { val: 0 }
  let final_label : Ref[String] = { val: "" }

  let _ = app.connect_activate(fn(gio_app) {
    let gapp : @Gtk.Application = @GtkRuntime.cast(gio_app).unwrap()
    let win = @Gtk.ApplicationWindow::new(gapp)
    win.set_title(title="MoonBit GTK 4 Counter")
    win.set_default_size(360, 220)

    let header = @Gtk.HeaderBar::new()
    win.set_titlebar(titlebar=header)

    let vbox = @Gtk.Box::new(@Gtk.Orientation::Vertical, 12)
    vbox.set_margin_top(24)
    vbox.set_margin_bottom(24)
    vbox.set_margin_start(24)
    vbox.set_margin_end(24)
    vbox.set_halign(@Gtk.Align::Center)
    vbox.set_valign(@Gtk.Align::Center)

    let label = @Gtk.Label::new(str="Count: 0")
    let btn = @Gtk.Button::new_with_label("Increment")
    let _ = btn.connect_clicked(fn(_b) {
      count.val += 1
      label.set_label("Count: \{count.val}")
    })

    vbox.append(label)
    vbox.append(btn)
    win.set_child(child=vbox)
    win.present()

    if smoke {
      @GtkRuntime.emit_void(btn, "clicked")
      @GtkRuntime.emit_void(btn, "clicked")
      final_label.val = label.get_label()
      let _ = @GtkRuntime.idle_add(fn() {
        win.close()
        gapp.quit()
        false
      })
    }
  })

  let rc = app.run()
  if smoke {
    if final_label.val != "Count: 2" || count.val != 2 {
      abort("counter smoke failed: label=\{final_label.val} count=\{count.val}")
    }
    println("counter smoke: ok (\{final_label.val})")
  }
  if rc != 0 {
    abort("gtk application exited with \{rc}")
  }
}
