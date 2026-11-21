///|
/// Wave 3B Native Linux Web & Media Studio combining:
/// - `@Adw` Libadwaita HIG window shell
/// - `@WebKit.WebView` embedded WebKitGTK 6.0 browser engine
/// - `@WebKit.WebView::evaluate_javascript_async` + `@JavaScriptCore.Value` async JS bridge
/// - `@Gst` GStreamer 1.24 multimedia pipeline check (`fakesrc ! fakesink` EOS)
/// Supports `--dark`, `--smoke`, and `--screenshot <out.png>`.
fn build_html(dark : Bool, gst_ver : String, gst_ok : Bool) -> String {
  let bg = if dark { "#1e1f24" } else { "#f6f8fc" }
  let card_bg = if dark { "#282a32" } else { "#ffffff" }
  let border = if dark { "#3a3d49" } else { "#d8e0ee" }
  let fg = if dark { "#eef2ff" } else { "#172033" }
  let muted = if dark { "#9ea8c3" } else { "#556482" }
  let accent = if dark { "#62a0ea" } else { "#1c71d8" }
  let html =
    $|<!doctype html>
    $|<html>
    $|<head>
    $|<meta charset="utf-8">
    $|<style>
    $|  * { box-sizing: border-box; margin: 0; padding: 0; }
    $|  body {
    $|    font-family: system-ui, -apple-system, sans-serif;
    $|    background: \{bg}; color: \{fg}; padding: 22px; line-height: 1.5;
    $|  }
    $|  .hero {
    $|    background: linear-gradient(135deg, #1c71d8 0%, #613583 100%);
    $|    color: #fff; border-radius: 14px; padding: 18px 22px; margin-bottom: 16px;
    $|  }
    $|  .hero h1 { font-size: 20px; margin-bottom: 4px; }
    $|  .hero p { font-size: 13px; opacity: 0.92; }
    $|  .grid { display: grid; grid-template-columns: repeat(3, 1fr); gap: 12px; margin-bottom: 16px; }
    $|  .card {
    $|    background: \{card_bg}; border: 1px solid \{border}; border-radius: 12px; padding: 14px;
    $|  }
    $|  .label { font-size: 11px; text-transform: uppercase; letter-spacing: 0.06em; color: \{muted}; }
    $|  .val { font-size: 19px; font-weight: 700; color: \{accent}; margin-top: 4px; }
    $|  .sub { font-size: 12px; color: \{muted}; margin-top: 2px; }
    $|  .footer {
    $|    background: \{card_bg}; border: 1px solid \{border}; border-radius: 12px;
    $|    padding: 12px 16px; font-size: 13px; color: \{muted};
    $|  }
    $|  #dom-badge { color: #2ec27e; font-weight: 700; }
    $|</style>
    $|</head>
    $|<body>
    $|  <div class="hero">
    $|    <h1>MoonBit Native × WebKitGTK 6.0</h1>
    $|    <p>Embedded HTML5/CSS3/JS engine alongside GTK 4, Libadwaita, and GStreamer</p>
    $|  </div>
    $|  <div class="grid">
    $|    <div class="card">
    $|      <div class="label">JavaScriptCore 6.0</div>
    $|      <div class="val" id="jsc-val">Evaluating via WebKit async...</div>
    $|      <div class="sub">evaluate_javascript_async</div>
    $|    </div>
    $|    <div class="card">
    $|      <div class="label">GStreamer 1.24</div>
    $|      <div class="val">EOS = \{gst_ok}</div>
    $|      <div class="sub">\{gst_ver}</div>
    $|    </div>
    $|    <div class="card">
    $|      <div class="label">WebKit DOM Script</div>
    $|      <div class="val" id="dom-badge">Booting...</div>
    $|      <div class="sub">Inline WebKit WebView JS</div>
    $|    </div>
    $|  </div>
    $|  <div class="footer">
    $|    Zero-Rust headerless C ABI • opraying/linux Wave 3B • Native Linux Stack
    $|  </div>
    $|</body>
    $|</html>
  html
}

///|
fn probe_gst() -> (String, Bool) {
  let ok_ref : Ref[Bool] = { val: false }
  try {
    ignore(@Gst.init_check())
    let pipe = @Gst.parse_launch("fakesrc num-buffers=2 ! fakesink")
    let bus = pipe.get_bus().unwrap()
    if pipe.set_state(@Gst.State::Playing) != @Gst.StateChangeReturn::Failure {
      match bus.timed_pop_filtered(2_000_000_000UL, @Gst.MessageType::eos()) {
        Some(_) => ok_ref.val = true
        None => ()
      }
      ignore(pipe.set_state(@Gst.State::Null))
    }
  } catch {
    e => println("gst probe error: \{e}")
  }
  (@Gst.version_string(), ok_ref.val)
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

  let (gst_ver, gst_ok) = probe_gst()
  let jsc_sum : Ref[Int] = { val: 0 }
  let loaded : Ref[Bool] = { val: false }
  let smoke_ok : Ref[Bool] = { val: false }

  let app = @Adw.Application::new(
    Some("org.opraying.linux.web_studio"),
    @Gio.ApplicationFlags::default_flags(),
  )

  app.run_async(fn(a, scope) {
    @Adw.StyleManager::get_default().set_prefer_dark(initial_dark)

    let win = @Adw.ApplicationWindow::new(a)
    win.set_title(title="MoonBit Web & Media Studio")
    win.set_default_size(780, 520)

    let toolbar_view = @Adw.ToolbarView::new()
    let header = @Adw.HeaderBar::new()
    let title = @Adw.WindowTitle::new(
      "MoonBit Web & Media Studio",
      "Wave 3B • WebKitGTK 6.0 • JavaScriptCore • GStreamer 1.24",
    )
    header.set_title_widget(title_widget=title)
    let badge = @Gtk.Label::new(
      str=if initial_dark { "WebKit 6 • Dark" } else { "WebKit 6 • Light" },
    )
    badge.set_css_classes(["caption", "dim-label"])
    header.pack_end(badge)
    toolbar_view.add_top_bar(header)

    let settings = @WebKit.Settings::new()
    settings.set_enable_javascript(true)

    let web = @WebKit.WebView::new()
    web.set_settings(settings)
    web.as_gtk_widget().set_hexpand(true)
    web.as_gtk_widget().set_vexpand(true)

    let load_done = @GtkRuntime.AsyncCond::new()
    let log_load = !screenshot_path.is_empty()
    let load_sid = web.connect_load_changed(fn(_wv, ev) {
      if log_load {
        println("web_studio load-changed ev=\{ev}")
      }
      if ev == @WebKit.LoadEvent::Finished {
        loaded.val = true
        load_done.broadcast()
      }
    })
    let fail_sid = web.connect_load_failed(fn(_wv, ev, uri, err) {
      println("web_studio load-failed ev=\{ev} uri=\{uri} err=\{err}")
      false
    })
    let term_sid = web.connect_web_process_terminated(fn(_wv, reason) {
      println("web_studio web-process-terminated reason=\{reason}")
    })

    toolbar_view.set_content(content=web)
    win.set_content(content=toolbar_view)
    win.present()

    let html = build_html(initial_dark, gst_ver, gst_ok)
    web.load_html(html, base_uri="https://opraying.org/")

    if smoke || !screenshot_path.is_empty() {
      scope.spawn_bg(async fn() {
        let _ = @GtkRuntime.with_timeout_ms(5000, async fn() {
          while !loaded.val {
            load_done.wait()
          }
        }) catch {
          _ => None
        }
        if loaded.val {
          try {
            let js_val = web.evaluate_javascript_async(
              "document.getElementById('jsc-val').textContent = '1 + 2×20 = 41'; document.getElementById('dom-badge').textContent = 'DOM + Async ✓'; 1 + 2 * 20",
              -1L,
            )
            jsc_sum.val = js_val.to_int32()
          } catch {
            e => println("web_studio eval_js error: \{e}")
          }
        }
        @GtkRuntime.disconnect(web, load_sid)
        @GtkRuntime.disconnect(web, fail_sid)
        @GtkRuntime.disconnect(web, term_sid)

        if smoke {
          smoke_ok.val = loaded.val && jsc_sum.val == 41 && gst_ok
          web.terminate_web_process()
          win.close()
        } else {
          @GtkRuntime.sleep_ms(400)
          let mut w = win.get_width().to_double()
          let mut h = win.get_height().to_double()
          if w <= 1.0 {
            w = 780.0
          }
          if h <= 1.0 {
            h = 520.0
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
                  println("web_studio screenshot error: \{e}")
                  false
                }
              }
              println(
                "web_studio screenshot saved=\{ok} loaded=\{loaded.val} jsc=\{jsc_sum.val} size=\{w.to_int()}x\{h.to_int()} path=\{screenshot_path}",
              )
            }
            None =>
              println("web_studio screenshot error: snapshot produced no RenderNode")
          }
          web.terminate_web_process()
          win.close()
        }
      })
    }
  })

  if smoke {
    if !smoke_ok.val {
      abort("web_studio smoke failed (loaded=\{loaded.val}, jsc=\{jsc_sum.val}, gst=\{gst_ok})")
    }
    println("web_studio smoke ok (loaded=\{loaded.val}, jsc=\{jsc_sum.val}, gst_ok=\{gst_ok})")
  }
}
