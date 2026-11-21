///|
/// Wave 3A Desktop Code Studio showcasing:
/// - `@Adw` Libadwaita HIG window shell + ForceLight / ForceDark styling
/// - `@Rsvg.Handle::render_cairo` SVG vector rendering inside `@Gtk.DrawingArea`
/// - `@GtkSource.View` & `@GtkSource.Buffer` syntax-highlighted code view
/// - Live status badges exercising `@Soup`, `@Secret`, and `@Notify` bindings
/// Supports `--dark`, `--smoke`, and `--screenshot <out.png>`.
fn build_logo_svg(dark : Bool) -> String {
  let bg = if dark { "#242938" } else { "#eaf2ff" }
  let stroke = if dark { "#4d7cfe" } else { "#1c71d8" }
  let accent = if dark { "#62a0ea" } else { "#1a5fb4" }
  let dot = if dark { "#f8e45c" } else { "#e66100" }
  let svg =
    $|<?xml version="1.0" encoding="UTF-8"?>
    $|<svg xmlns="http://www.w3.org/2000/svg" width="56" height="56" viewBox="0 0 56 56">
    $|  <rect x="3" y="3" width="50" height="50" rx="14" fill="\{bg}" stroke="\{stroke}" stroke-width="2.5"/>
    $|  <path d="M21 19 L13 28 L21 37" fill="none" stroke="\{accent}" stroke-width="3.5" stroke-linecap="round" stroke-linejoin="round"/>
    $|  <path d="M35 19 L43 28 L35 37" fill="none" stroke="\{accent}" stroke-width="3.5" stroke-linecap="round" stroke-linejoin="round"/>
    $|  <circle cx="28" cy="28" r="4.5" fill="\{dot}"/>
    $|</svg>
  svg
}

///|
fn sample_source() -> String {
  let code =
    #|// MoonBit Native Linux App (GTK 4 + Libadwaita + GtkSource + Rsvg)
    #|#include <stdint.h>
    #|
    #|struct DesktopMetrics {
    #|  int32_t gobject_leaks;
    #|  int32_t closure_leaks;
    #|  double  ffi_ns;
    #|};
    #|
    #|int on_frame(struct DesktopMetrics *m) {
    #|  if (m->gobject_leaks == 0 && m->closure_leaks == 0) {
    #|    return 200; /* Soup / Rsvg / Secret / Notify ready */
    #|  }
    #|  return 500;
    #|}
  code
}

///|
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

  // Probe Soup, Secret, Notify cleanly before launching UI
  let msg = @Soup.Message::new("GET", "https://opraying.org/linux/wave3").unwrap()
  msg.get_request_headers().append("User-Agent", "mbt-linux/0.1")
  let ua = msg.get_request_headers().get_one("User-Agent").unwrap_or("none")

  let sec = @Secret.Value::new("ok-secret", -1L, "text/plain")
  let sec_ok = sec.get_text() == Some("ok-secret")

  ignore(@Notify.init_(app_name="mbt-code-studio"))
  let notify_ok = @Notify.is_initted()

  let app = @Adw.Application::new(
    Some("org.opraying.linux.code_studio"),
    @Gio.ApplicationFlags::default_flags(),
  )
  let dark_mode : Ref[Bool] = { val: initial_dark }
  let smoke_ok : Ref[Bool] = { val: false }

  app.run_async(fn(a, scope) {
    @GtkSource.init_()
    @Adw.StyleManager::get_default().set_prefer_dark(initial_dark)

    let win = @Adw.ApplicationWindow::new(a)
    win.set_title(title="MoonBit Code Studio")
    win.set_default_size(740, 660)

    let toolbar_view = @Adw.ToolbarView::new()
    let header = @Adw.HeaderBar::new()
    let title = @Adw.WindowTitle::new(
      "MoonBit Code Studio",
      "Wave 3A • GtkSource 5 • Rsvg 2.58 • Soup • Secret • Notify",
    )
    header.set_title_widget(title_widget=title)

    let badge = @Gtk.Label::new(
      str=if initial_dark { "Adwaita-dark" } else { "Adwaita" },
    )
    badge.set_css_classes(["caption", "dim-label"])
    header.pack_end(badge)
    toolbar_view.add_top_bar(header)

    let root = @Gtk.Box::new(@Gtk.Orientation::Vertical, 14)
    root.set_margin_top(16)
    root.set_margin_bottom(16)
    root.set_margin_start(18)
    root.set_margin_end(18)

    // Top banner row: Rsvg SVG canvas + Wave 3A telemetry
    let hero_card = @Gtk.Box::new(@Gtk.Orientation::Horizontal, 14)
    hero_card.set_css_classes(["card"])
    hero_card.set_margin_top(2)

    let logo_area = @Gtk.DrawingArea::new()
    logo_area.set_content_width(64)
    logo_area.set_content_height(64)
    logo_area.set_margin_top(10)
    logo_area.set_margin_bottom(10)
    logo_area.set_margin_start(14)
    logo_area.set_draw_func(draw_func=fn(_da, cr : @Cairo.Context, _w, _h) {
      try {
        let svg = build_logo_svg(dark_mode.val)
        let h = @Rsvg.Handle::new_from_data(@GtkRuntime.utf8_bytes(svg))
        ignore(h.render_cairo(cr))
      } catch {
        e => println("rsvg draw error: \{e}")
      }
    })
    hero_card.append(logo_area)

    let meta_box = @Gtk.Box::new(@Gtk.Orientation::Vertical, 4)
    meta_box.set_valign(@Gtk.Align::Center)
    meta_box.set_hexpand(true)
    meta_box.set_margin_end(14)

    let h_title = @Gtk.Label::new(str="Vector Emblem Rendered via Rsvg.Handle")
    h_title.set_halign(@Gtk.Align::Start)
    h_title.set_css_classes(["heading"])
    meta_box.append(h_title)

    let h_sub = @Gtk.Label::new(
      str="Soup UA=\{ua} • Secret=\{sec_ok} • Notify=\{notify_ok}",
    )
    h_sub.set_halign(@Gtk.Align::Start)
    h_sub.set_css_classes(["caption", "dim-label"])
    meta_box.append(h_sub)
    hero_card.append(meta_box)

    let theme_switch = @Gtk.Switch::new()
    theme_switch.set_valign(@Gtk.Align::Center)
    theme_switch.set_margin_end(14)
    theme_switch.set_active(initial_dark)
    hero_card.append(theme_switch)

    root.append(hero_card)

    // Code Editor Card (GtkSource.View + Buffer + StyleScheme)
    let lm = @GtkSource.LanguageManager::get_default()
    let lang = lm.get_language("c")
    let sm = @GtkSource.StyleSchemeManager::get_default()

    let buffer = match lang {
      Some(l) => @GtkSource.Buffer::new_with_language(l)
      None => @GtkSource.Buffer::new()
    }
    buffer.as_gtk_text_buffer().set_text(sample_source(), -1)

    let init_scheme = sm.get_scheme(
      if initial_dark { "Adwaita-dark" } else { "Adwaita" },
    )
    match init_scheme {
      Some(s) => buffer.set_style_scheme(scheme=s)
      None => ()
    }

    let source_view = @GtkSource.View::new_with_buffer(buffer)
    source_view.set_show_line_numbers(true)
    source_view.set_highlight_current_line(true)
    source_view.set_tab_width(2U)
    source_view.as_gtk_text_view().set_monospace(true)
    source_view.as_gtk_text_view().set_editable(false)
    source_view.as_gtk_widget().set_vexpand(true)

    let editor_frame = @Gtk.Frame::new()
    let scroller = @Gtk.ScrolledWindow::new()
    scroller.set_vexpand(true)
    scroller.set_child(child=source_view)
    editor_frame.set_child(child=scroller)
    root.append(editor_frame)

    let buf_weak = @GtkRuntime.WeakRef::new(buffer)
    let badge_weak = @GtkRuntime.WeakRef::new(badge)
    let logo_weak = @GtkRuntime.WeakRef::new(logo_area)

    let _ = theme_switch.connect_notify(detail="active", fn(obj, _pspec) {
      let active = match (@GtkRuntime.cast(obj) : @Gtk.Switch?) {
        Some(sw) => sw.get_active()
        None => dark_mode.val
      }
      dark_mode.val = active
      @Adw.StyleManager::get_default().set_prefer_dark(active)
      let scheme_name = if active { "Adwaita-dark" } else { "Adwaita" }
      match @GtkSource.StyleSchemeManager::get_default().get_scheme(scheme_name) {
        Some(s) =>
          match buf_weak.get() {
            Some(bh) => {
              let b : @GtkSource.Buffer = @GtkRuntime.GObjectClass::from_gobject(
                bh,
              )
              b.set_style_scheme(scheme=s)
            }
            None => ()
          }
        None => ()
      }
      match badge_weak.get() {
        Some(lh) => {
          let l : @Gtk.Label = @GtkRuntime.GObjectClass::from_gobject(lh)
          l.set_label(scheme_name)
        }
        None => ()
      }
      match logo_weak.get() {
        Some(dh) => {
          let d : @Gtk.DrawingArea = @GtkRuntime.GObjectClass::from_gobject(dh)
          d.queue_draw()
        }
        None => ()
      }
    })

    toolbar_view.set_content(content=root)
    win.set_content(content=toolbar_view)
    win.present()

    if smoke {
      scope.spawn_bg(async fn() {
        @GtkRuntime.yield_now()
        theme_switch.set_active(!initial_dark)
        @GtkRuntime.yield_now()
        smoke_ok.val = sec_ok && notify_ok && source_view.get_show_line_numbers()
        @Adw.StyleManager::get_default().set_prefer_dark(false)
        win.close()
      })
    } else if !screenshot_path.is_empty() {
      scope.spawn_bg(async fn() {
        @GtkRuntime.sleep_ms(320)
        let mut w = win.get_width().to_double()
        let mut h = win.get_height().to_double()
        if w <= 1.0 {
          w = 740.0
        }
        if h <= 1.0 {
          h = 660.0
        }
        let paintable = @Gtk.WidgetPaintable::new(widget=win)
        let snap = @Gtk.Snapshot::new()
        paintable.snapshot(snap, w, h)
        match snap.to_node() {
          Some(node) => {
            let renderer = @Gsk.CairoRenderer::new()
            let ok = try {
              ignore(renderer.realize())
              let tex = renderer.render_texture(node)
              let saved = tex.save_to_png(screenshot_path)
              renderer.unrealize()
              saved
            } catch {
              e => {
                println("code_studio screenshot error: \{e}")
                false
              }
            }
            println(
              "code_studio screenshot saved=\{ok} size=\{w.to_int()}x\{h.to_int()} path=\{screenshot_path}",
            )
          }
          None =>
            println("code_studio screenshot error: snapshot produced no RenderNode")
        }
        win.close()
      })
    }
  })

  @Notify.uninit()
  if smoke {
    if !smoke_ok.val {
      abort("code_studio smoke failed")
    }
    println("code_studio smoke ok (sec=\{sec_ok}, notify=\{notify_ok})")
  }
}
