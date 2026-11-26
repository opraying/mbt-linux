///|
/// Modern GNOME HIG Libadwaita showcase powered by `Adw.Application::run_async`
/// (`moonbitlang/core/async` + `GLibMainLoopDriver`), SwitchRow Light/Dark
/// toggling, ToastOverlay feedback, and adaptive Cairo 2D vector graphics.
/// Supports `--dark`, `--smoke`, and `--screenshot <out.png>`.
fn main {
  let mut smoke = false
  let mut initial_dark = false
  let mut screenshot_path = ""
  let args = @env.args()
  let mut i = 1
  while i < args.length() {
    if args[i] == "--smoke" {
      smoke = true
    } else if args[i] == "--dark" {
      initial_dark = true
    } else if args[i] == "--screenshot" && i + 1 < args.length() {
      screenshot_path = args[i + 1]
      i += 1
    }
    i += 1
  }

  let count : Ref[Int32] = { val: 42, }
  let dark_mode : Ref[Bool] = { val: initial_dark, }
  let smoke_ok : Ref[Bool] = { val: false, }

  @Adw.run_app_async("org.opraying.linux.adw_showcase", fn(a, scope) {
    let style = @Adw.StyleManager::get_default()
    style.set_prefer_dark(initial_dark)

    let win = @Adw.ApplicationWindow::new(a)
    win.set_title("MoonBit × Libadwaita")
    win.set_default_size(680, 740)

    let toast_overlay = @Adw.ToastOverlay::new()
    let toolbar_view = @Adw.ToolbarView::new()

    // HeaderBar with Adw.WindowTitle + theme pill badge
    let header = @Adw.HeaderBar::new()
    let win_title = @Adw.WindowTitle::new(
      "MoonBit Native × Libadwaita", "GNOME HIG • GLibMainLoopDriver • Wayland/X11 Ready",
    )
    header.set_title_widget(win_title)
    let badge = @Gtk.Label::new(
      if initial_dark {
        "Adw 1.5 • Dark"
      } else {
        "Adw 1.5 • Light"
      },
    )
    badge.set_css_classes(["caption", "dim-label"])
    header.pack_end(badge)
    toolbar_view.add_top_bar(header)

    // Scrollable main content clamped to GNOME HIG width
    let clamp = @Adw.Clamp::new()
    clamp.set_maximum_size(600)
    clamp.set_tightening_threshold(400)

    let content_box = @Gtk.Box::new(@Gtk.Orientation::Vertical, 18)
    content_box.set_margin_top(20)
    content_box.set_margin_bottom(22)
    content_box.set_margin_start(16)
    content_box.set_margin_end(16)

    // Group 1: Appearance and Interactive Controls
    let ctrl_group = @Adw.PreferencesGroup::new()
    ctrl_group.set_title("Appearance &amp; Controls")
    ctrl_group.set_description(
      Some("Native Adwaita widgets bound via headerless C ABI + MoonBit GC"),
    )

    let dark_row = @Adw.SwitchRow::new()
    dark_row.set_title("Dark Appearance")
    dark_row.set_subtitle(
      "Switches AdwStyleManager between ForceLight and ForceDark",
    )
    dark_row.set_active(initial_dark)
    ctrl_group.add(dark_row)

    let counter_row = @Adw.ActionRow::new()
    counter_row.set_title("Interactive Telemetry Value")
    counter_row.set_subtitle(
      "Count: \{count.val} (updates live Cairo bar series)",
    )

    let btn_box = @Gtk.Box::new(@Gtk.Orientation::Horizontal, 6)
    btn_box.set_valign(@Gtk.Align::Center)
    let dec_btn = @Gtk.Button::new_with_label("-5")
    let inc_btn = @Gtk.Button::new_with_label("+5")
    inc_btn.set_css_classes(["suggested-action"])
    btn_box.append(dec_btn)
    btn_box.append(inc_btn)
    counter_row.add_suffix(btn_box)
    ctrl_group.add(counter_row)

    let toast_row = @Adw.ActionRow::new()
    toast_row.set_title("Toast Notification")
    toast_row.set_subtitle("Dispatches Adw.Toast into Adw.ToastOverlay")
    let toast_btn = @Gtk.Button::new_with_label("Send Toast")
    toast_btn.set_valign(@Gtk.Align::Center)
    toast_btn.set_css_classes(["pill"])
    toast_row.add_suffix(toast_btn)
    ctrl_group.add(toast_row)

    content_box.append(ctrl_group)

    // Group 2: Adaptive Light/Dark Cairo 2D Canvas
    let chart_group = @Adw.PreferencesGroup::new()
    chart_group.set_title("Cairo 2D Vector Telemetry")
    chart_group.set_description(
      Some(
        "Custom DrawingArea rendered synchronously with active Adwaita palette",
      ),
    )

    let canvas_frame = @Gtk.Box::new(@Gtk.Orientation::Vertical, 0)
    canvas_frame.set_css_classes(["card"])
    canvas_frame.set_margin_top(4)

    let canvas = @Gtk.DrawingArea::new()
    canvas.set_content_height(126)
    canvas.set_hexpand(true)
    canvas.set_draw_func(
      Some(fn(_da, cr : @Cairo.Context, width, height) {
        let w = width.to_double()
        let h = height.to_double()
        let is_dark = dark_mode.val

        if is_dark {
          cr.set_source_rgba(0.15, 0.16, 0.19, 1.0)
        } else {
          cr.set_source_rgba(0.98, 0.99, 1.0, 1.0)
        }
        cr.rounded_rect(0.0, 0.0, w, h, 10.0)
        cr.fill_preserve()

        if is_dark {
          cr.set_source_rgba(0.28, 0.30, 0.35, 1.0)
        } else {
          cr.set_source_rgba(0.84, 0.87, 0.93, 1.0)
        }
        cr.set_line_width(1.0)
        cr.stroke()

        if is_dark {
          cr.set_source_rgba(0.24, 0.26, 0.31, 1.0)
        } else {
          cr.set_source_rgba(0.90, 0.92, 0.96, 1.0)
        }
        for k in 1..<4 {
          let gy = 16.0 + (h - 32.0) * (k.to_double() / 4.0)
          cr.move_to(16.0, gy)
          cr.line_to(w - 16.0, gy)
          cr.stroke()
        }

        let dyn_raw = count.val.to_double() % 100.0 / 100.0
        let dyn_v = if dyn_raw < 0.28 { 0.28 } else { dyn_raw }
        let bars : Array[Double] = [0.38, 0.56, 0.49, 0.82, 0.67, dyn_v, 0.91]
        let n = bars.length().to_double()
        let pad_x = 20.0
        let gap = 12.0
        let bar_w = (w - pad_x * 2.0 - gap * (n - 1.0)) / n
        let plot_h = h - 32.0
        let base_y = h - 14.0
        let pi2 = 6.283185307179586

        for idx in 0..<bars.length() {
          let bx = pad_x + idx.to_double() * (bar_w + gap)
          let bh = plot_h * bars[idx]
          let by = base_y - bh
          let t = idx.to_double() / (n - 1.0)
          if is_dark {
            cr.set_source_rgba(0.22 + 0.16 * t, 0.54 + 0.22 * t, 0.96, 0.94)
          } else {
            cr.set_source_rgba(
              0.11 + 0.10 * t,
              0.38 + 0.24 * t,
              0.86 - 0.10 * t,
              0.92,
            )
          }
          cr.rounded_rect(bx, by, bar_w, bh, 6.0)
          cr.fill()

          if is_dark {
            cr.set_source_rgba(0.65, 0.84, 1.0, 0.95)
          } else {
            cr.set_source_rgba(0.10, 0.28, 0.62, 0.90)
          }
          cr.arc(bx + bar_w / 2.0, by - 5.0, 2.5, 0.0, pi2)
          cr.fill()
        }
      }),
    )
    canvas_frame.append(canvas)
    chart_group.add(canvas_frame)
    content_box.append(chart_group)

    // Group 3: Linux Native Stack overview
    let stack_group = @Adw.PreferencesGroup::new()
    stack_group.set_title("Linux Native Stack")

    let r1 = @Adw.ActionRow::new()
    r1.set_title("Toolkit &amp; Theme Engine")
    r1.set_subtitle("Adw 1.5 + GTK 4.14 + Pango/Cairo/Gsk")
    stack_group.add(r1)

    let r2 = @Adw.ActionRow::new()
    r2.set_title("Unified Async Runtime")
    r2.set_subtitle(
      "moonbitlang/core/async driven by zero-polling GLibMainLoopDriver",
    )
    stack_group.add(r2)

    let r3 = @Adw.ActionRow::new()
    r3.set_title("XDG Desktop Portal")
    r3.set_subtitle(
      "Pure MoonBit async D-Bus client (org.freedesktop.portal.Desktop)",
    )
    stack_group.add(r3)

    content_box.append(stack_group)

    clamp.set_child(Some(content_box))
    let scrolled = @Gtk.ScrolledWindow::new()
    scrolled.set_child(Some(clamp))
    toolbar_view.set_content(Some(scrolled))
    toast_overlay.set_child(Some(toolbar_view))
    win.set_content(Some(toast_overlay))

    // Wire signals using WeakRef so window destruction stays 100% cycle-free
    let badge_weak = @LinuxRuntime.WeakRef::new(badge)
    let canvas_weak = @LinuxRuntime.WeakRef::new(canvas)
    let counter_weak = @LinuxRuntime.WeakRef::new(counter_row)
    let overlay_weak = @LinuxRuntime.WeakRef::new(toast_overlay)

    let _ = dark_row.connect_notify(detail="active", fn(obj, _pspec) {
      let active = match (@LinuxRuntime.cast(obj) : @Adw.SwitchRow?) {
        Some(sr) => sr.active()
        None => dark_mode.val
      }
      dark_mode.val = active
      @Adw.StyleManager::get_default().set_prefer_dark(active)
      match badge_weak.get() {
        Some(h) => {
          let b : @Gtk.Label = h
          b.set_label(
            if active {
              "Adw 1.5 • Dark"
            } else {
              "Adw 1.5 • Light"
            },
          )
        }
        None => ()
      }
      match canvas_weak.get() {
        Some(h) => {
          let c : @Gtk.DrawingArea = h
          c.queue_draw()
        }
        None => ()
      }
    })

    let _ = inc_btn.connect_clicked(fn(_b) {
      count.val += 5
      match counter_weak.get() {
        Some(h) => {
          let r : @Adw.ActionRow = h
          r.set_subtitle("Count: \{count.val} (updates live Cairo bar series)")
        }
        None => ()
      }
      match canvas_weak.get() {
        Some(h) => {
          let c : @Gtk.DrawingArea = h
          c.queue_draw()
        }
        None => ()
      }
    })

    let _ = dec_btn.connect_clicked(fn(_b) {
      count.val -= 5
      match counter_weak.get() {
        Some(h) => {
          let r : @Adw.ActionRow = h
          r.set_subtitle("Count: \{count.val} (updates live Cairo bar series)")
        }
        None => ()
      }
      match canvas_weak.get() {
        Some(h) => {
          let c : @Gtk.DrawingArea = h
          c.queue_draw()
        }
        None => ()
      }
    })

    let _ = toast_btn.connect_clicked(fn(_b) {
      match overlay_weak.get() {
        Some(h) => {
          let ov : @Adw.ToastOverlay = h
          ov.add_toast(@Adw.Toast::new("Hello from MoonBit × Adw!"))
        }
        None => ()
      }
    })

    win.present()

    if smoke {
      scope.spawn_bg(async fn() {
        @LinuxRuntime.yield_now()
        dark_row.set_active(true)
        @LinuxRuntime.emit_void(inc_btn, "clicked")
        @LinuxRuntime.emit_void(toast_btn, "clicked")
        @LinuxRuntime.yield_now()
        smoke_ok.val = dark_mode.val && count.val == 47
        @Adw.StyleManager::get_default().set_prefer_dark(false)
        win.close()
      })
    } else if !screenshot_path.is_empty() {
      scope.spawn_bg(async fn() {
        @LinuxRuntime.sleep_ms(300)
        let mut w = win.width().to_double()
        let mut h = win.height().to_double()
        if w <= 1.0 {
          w = 680.0
        }
        if h <= 1.0 {
          h = 680.0
        }
        let paintable = @Gtk.WidgetPaintable::new(Some(win))
        let snap = @Gtk.Snapshot::new()
        paintable.snapshot(snap, w, h)
        match snap.to_node() {
          Some(node) => {
            let renderer = @Gsk.CairoRenderer::new()
            let ok = try {
              ignore(renderer.realize(None))
              let tex = renderer.render_texture(node)
              let saved = tex.save_to_png(screenshot_path)
              renderer.unrealize()
              saved
            } catch {
              e => {
                println("adw_showcase screenshot error: \{e}")
                false
              }
            }
            println(
              "adw_showcase screenshot saved=\{ok} dark=\{dark_mode.val} size=\{w.to_int()}x\{h.to_int()} path=\{screenshot_path}",
            )
          }
          None =>
            println(
              "adw_showcase screenshot error: snapshot produced no RenderNode",
            )
        }
        win.close()
      })
    }
  })

  if smoke {
    if !smoke_ok.val {
      abort("adw_showcase smoke failed")
    }
    println("adw_showcase smoke ok (count=\{count.val}, dark=\{dark_mode.val})")
  }
}
