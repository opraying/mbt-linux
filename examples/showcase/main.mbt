///|
/// Rich GTK 4 Showcase app demonstrating custom CSS, HeaderBar, counter controls,
/// Entry (UTF-8 / CJK / emoji), Switch, CheckButton, Scale, ProgressBar,
/// StringList (`Array[String]` -> GStrv), and headless `--screenshot <out.png>`.
fn build_css() -> String {
  let css =
    #|window {
    #|  background-color: #f3f6fb;
    #|}
    #|headerbar {
    #|  background: linear-gradient(90deg, #1d3557, #2b59c3);
    #|  color: #ffffff;
    #|}
    #|headerbar windowcontrols button {
    #|  color: #ffffff;
    #|}
    #|.badge-pill {
    #|  background-color: rgba(255, 255, 255, 0.20);
    #|  color: #ffffff;
    #|  border-radius: 999px;
    #|  padding: 3px 10px;
    #|  margin-right: 6px;
    #|  font-weight: 700;
    #|  font-size: 11px;
    #|}
    #|.hero-title {
    #|  font-size: 22px;
    #|  font-weight: 800;
    #|  color: #162447;
    #|}
    #|.hero-sub {
    #|  font-size: 13px;
    #|  color: #4f628e;
    #|}
    #|.card {
    #|  background-color: #ffffff;
    #|  border-radius: 12px;
    #|  border: 1px solid #d7e0ef;
    #|  padding: 16px;
    #|  box-shadow: 0 2px 8px rgba(22, 36, 71, 0.06);
    #|}
    #|.section-title {
    #|  font-size: 13px;
    #|  font-weight: 700;
    #|  color: #364f6b;
    #|}
    #|.count-readout {
    #|  font-size: 20px;
    #|  font-weight: 800;
    #|  color: #1e56a0;
    #|  min-width: 120px;
    #|}
    #|.chip {
    #|  background-color: #e9f0ff;
    #|  color: #1e40af;
    #|  border-radius: 8px;
    #|  padding: 4px 10px;
    #|  font-weight: 600;
    #|  font-size: 12px;
    #|}
  css
}

///|
fn main {
  let mut smoke = false
  let mut screenshot_path = ""
  let args = @env.args()
  let mut i = 1
  while i < args.length() {
    if args[i] == "--smoke" {
      smoke = true
    } else if args[i] == "--screenshot" && i + 1 < args.length() {
      screenshot_path = args[i + 1]
      i += 1
    }
    i += 1
  }

  let count : Ref[Int32] = { val: 42, }
  let smoke_label : Ref[String] = { val: "", }
  let smoke_tags : Ref[Array[String]] = { val: [], }

  @Gtk.run_app_async("org.opraying.linux.showcase", async fn(gapp, scope) {
    let win = @Gtk.ApplicationWindow::new(gapp)
    win.set_title("MoonBit Native × GTK 4")
    win.set_default_size(660, 620)

    let css = @Gtk.CssProvider::new()
    css.load_from_css(build_css())
    match @Gdk.Display::get_default() {
      Some(disp) => @Gtk.add_css_provider_for_display(disp, css)
      None => ()
    }

    // HeaderBar with badge
    let header = @Gtk.HeaderBar::new()
    let title_lbl = @Gtk.Label::new("MoonBit GTK 4 Showcase")
    header.set_title_widget(title_lbl)
    let badge = @Gtk.Label::new("opraying/linux • GTK 4.14")
    badge.set_css_classes(["badge-pill"])
    header.pack_end(badge)
    win.set_titlebar(Some(header))

    let root = @Gtk.Box::new(@Gtk.Orientation::Vertical, 14)
    root.set_margin_top(18)
    root.set_margin_bottom(18)
    root.set_margin_start(20)
    root.set_margin_end(20)

    // Hero banner
    let hero_title = @Gtk.Label::new("MoonBit Native Desktop (Linux GTK 4)")
    hero_title.set_halign(@Gtk.Align::Start)
    hero_title.set_css_classes(["hero-title"])
    let hero_sub = @Gtk.Label::new(
      "Zero-Rust Headerless FFI  •  GLib + core/async  •  Idiomatic GStrv & Signals",
    )
    hero_sub.set_halign(@Gtk.Align::Start)
    hero_sub.set_css_classes(["hero-sub"])
    root.append(hero_title)
    root.append(hero_sub)

    // Card 1: Counter Controls
    let card1 = @Gtk.Box::new(@Gtk.Orientation::Vertical, 10)
    card1.set_css_classes(["card"])
    let c1_title = @Gtk.Label::new("Interactive Signal Controls")
    c1_title.set_halign(@Gtk.Align::Start)
    c1_title.set_css_classes(["section-title"])
    card1.append(c1_title)

    let row1 = @Gtk.Box::new(@Gtk.Orientation::Horizontal, 10)
    let count_lbl = @Gtk.Label::new("Count: \{count.val}")
    count_lbl.set_css_classes(["count-readout"])
    count_lbl.set_halign(@Gtk.Align::Start)
    count_lbl.set_hexpand(true)

    let dec_btn = @Gtk.Button::new_with_label("-1")
    let inc_btn = @Gtk.Button::new_with_label("+1 Increment")
    inc_btn.set_css_classes(["suggested-action"])
    let reset_btn = @Gtk.Button::new_with_label("Reset")

    row1.append(count_lbl)
    row1.append(dec_btn)
    row1.append(inc_btn)
    row1.append(reset_btn)
    card1.append(row1)
    root.append(card1)

    // Card 2: Form & Status Widgets
    let card2 = @Gtk.Box::new(@Gtk.Orientation::Vertical, 12)
    card2.set_css_classes(["card"])
    let c2_title = @Gtk.Label::new("Widgets, UTF-8 Marshaling & Async Progress")
    c2_title.set_halign(@Gtk.Align::Start)
    c2_title.set_css_classes(["section-title"])
    card2.append(c2_title)

    let entry = @Gtk.Entry::new()
    entry.set_text(
      "Hello from MoonBit! — Native GTK 4 & GLib Async • UTF-8",
    )
    card2.append(entry)

    let toggle_row = @Gtk.Box::new(@Gtk.Orientation::Horizontal, 16)
    let sw_lbl = @Gtk.Label::new("GLib Async Driver")
    let sw = @Gtk.Switch::new()
    sw.set_active(true)
    let chk = @Gtk.CheckButton::new_with_label("ASan + TSan Verified (0 leaks)")
    chk.set_active(true)
    toggle_row.append(sw_lbl)
    toggle_row.append(sw)
    toggle_row.append(chk)
    card2.append(toggle_row)

    let scale = @Gtk.Scale::new_with_range(
      @Gtk.Orientation::Horizontal,
      0.0,
      100.0,
      1.0,
    )
    scale.set_value(76.0)
    card2.append(scale)

    let progress = @Gtk.ProgressBar::new()
    progress.set_fraction(0.76)
    progress.set_show_text(true)
    progress.set_text(Some("76% — Native GTK 4 Pipeline Active"))
    card2.append(progress)
    root.append(card2)

    // Card 3: StringList (Array[String] -> GStrv) capability chips
    let card3 = @Gtk.Box::new(@Gtk.Orientation::Vertical, 8)
    card3.set_css_classes(["card"])
    let c3_title = @Gtk.Label::new("StringList (Array[String] Auto-Conversion)")
    c3_title.set_halign(@Gtk.Align::Start)
    c3_title.set_css_classes(["section-title"])
    card3.append(c3_title)

    let chips = @Gtk.Box::new(@Gtk.Orientation::Horizontal, 8)
    let items = @Gtk.StringList::from_array([
      "GLib 2.80", "Gio Async", "Gsk.Transform", "GTK 4.14", "Cairo 2D",
    ])
    for item in items.iter() {
      smoke_tags.val.push(item)
      let chip = @Gtk.Label::new(item)
      chip.set_css_classes(["chip"])
      chips.append(chip)
    }
    card3.append(chips)
    root.append(card3)

    // Card 4: Live Custom Cairo DrawingArea (Notified C Callback + Cairo 2D)
    let card4 = @Gtk.Box::new(@Gtk.Orientation::Vertical, 8)
    card4.set_css_classes(["card"])
    let c4_title = @Gtk.Label::new(
      "Custom Cairo 2D Canvas (DrawingArea::set_draw_func)",
    )
    c4_title.set_halign(@Gtk.Align::Start)
    c4_title.set_css_classes(["section-title"])
    card4.append(c4_title)

    let canvas = @Gtk.DrawingArea::new()
    canvas.set_content_height(96)
    canvas.set_hexpand(true)
    canvas.set_draw_func(
      Some(fn(_da, cr : @Cairo.Context, width, height) {
        let w = width.to_double()
        let h = height.to_double()
        // Soft chart card frame
        cr.set_source_rgba(0.97, 0.98, 1.0, 1.0)
        cr.rounded_rect(0.0, 0.0, w, h, 8.0)
        cr.fill_preserve()
        cr.set_source_rgba(0.84, 0.88, 0.94, 1.0)
        cr.set_line_width(1.0)
        cr.stroke()

        // Subtle horizontal guide lines
        cr.set_source_rgba(0.89, 0.92, 0.96, 1.0)
        cr.set_line_width(1.0)
        for k in 1..<4 {
          let gy = 14.0 + (h - 28.0) * (k.to_double() / 4.0)
          cr.move_to(14.0, gy)
          cr.line_to(w - 14.0, gy)
          cr.stroke()
        }

        // Live vector bar series synced with interactive count
        let dynamic_v = count.val.to_double() % 100.0 / 100.0
        let dyn_clamped = if dynamic_v < 0.25 { 0.25 } else { dynamic_v }
        let bars : Array[Double] = [0.42, 0.65, 0.54, 0.88, 0.72, dyn_clamped]
        let n = bars.length().to_double()
        let pad_x = 18.0
        let gap = 12.0
        let usable_w = w - pad_x * 2.0
        let bar_w = (usable_w - gap * (n - 1.0)) / n
        let plot_h = h - 26.0
        let base_y = h - 13.0
        let pi2 = 6.283185307179586

        for i in 0..<bars.length() {
          let bx = pad_x + i.to_double() * (bar_w + gap)
          let bh = plot_h * bars[i]
          let by = base_y - bh
          let t = i.to_double() / (n - 1.0)
          cr.set_source_rgba(
            0.11 + 0.05 * t,
            0.35 + 0.32 * t,
            0.78 - 0.14 * t,
            0.92,
          )
          cr.rounded_rect(bx, by, bar_w, bh, 5.0)
          cr.fill()

          // Accent dot centered above each bar
          cr.set_source_rgba(0.08, 0.24, 0.54, 0.9)
          cr.arc(bx + bar_w / 2.0, by - 4.0, 2.5, 0.0, pi2)
          cr.fill()
        }
      }),
    )
    card4.append(canvas)
    root.append(card4)

    let _ = dec_btn.connect_clicked(fn(_b) {
      count.val -= 1
      count_lbl.set_label("Count: \{count.val}")
      canvas.queue_draw()
    })
    let _ = inc_btn.connect_clicked(fn(_b) {
      count.val += 1
      count_lbl.set_label("Count: \{count.val}")
      canvas.queue_draw()
    })
    let _ = reset_btn.connect_clicked(fn(_b) {
      count.val = 0
      count_lbl.set_label("Count: 0")
      canvas.queue_draw()
    })

    win.set_child(Some(root))
    win.present()

    if smoke {
      @LinuxRuntime.emit_void(inc_btn, "clicked")
      @LinuxRuntime.emit_void(inc_btn, "clicked")
      @LinuxRuntime.emit_void(dec_btn, "clicked")
      @LinuxRuntime.yield_now()
      smoke_label.val = count_lbl.label()
      win.close()
    } else if !screenshot_path.is_empty() {
      scope.spawn_bg(async fn() {
        @LinuxRuntime.sleep_ms(250)
        let mut w = win.width().to_double()
        let mut h = win.height().to_double()
        if w <= 1.0 {
          w = 660.0
        }
        if h <= 1.0 {
          h = 620.0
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
                println("showcase screenshot error: \{e}")
                false
              }
            }
            println(
              "showcase screenshot saved=\{ok} size=\{w.to_int()}x\{h.to_int()} path=\{screenshot_path}",
            )
          }
          None =>
            println(
              "showcase screenshot error: snapshot produced no RenderNode",
            )
        }
        win.close()
      })
    }
  })

  if smoke {
    if smoke_label.val != "Count: 43" || smoke_tags.val.length() != 5 {
      abort(
        "showcase smoke failed: label=\{smoke_label.val} tags=\{smoke_tags.val.length()}",
      )
    }
    println(
      "showcase smoke: ok (\{smoke_label.val}, tags=\{smoke_tags.val.length()})",
    )
  }
}
