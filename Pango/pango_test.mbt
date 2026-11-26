///|
test "pango: Alignment and FontDescription" {
  let fd = @Pango.FontDescription::from_string("Sans Bold 14")
  assert_eq(fd.family(), Some("Sans"))
  assert_eq(@Pango.Alignment::Center.to_raw(), 1)

  // LNX-02 & LNX-03 Pango.Rectangle fields + Layout extents / index_to_pos
  let pr = @Pango.Rectangle::new(x=1, y=2, width=30, height=40)
  assert_eq(pr.x(), 1)
  assert_eq(pr.y(), 2)
  assert_eq(pr.width(), 30)
  assert_eq(pr.height(), 40)
  pr.set_width(55)
  assert_eq(pr.width(), 55)
}

///|
test "pango: LNX-06 HarfBuzz metrics, FontConfig app font loading, GlyphString & LayoutLine readback" {
  let before_obj = @LinuxRuntime.live_gobjects()
  let before_box = @LinuxRuntime.live_boxed()

  fn scope() -> Unit raise {
    let fm = match @Pango.FontMap::new_ft2() {
      Some(m) => m
      None => return
    }
    let font_path = "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf"
    assert_true(@Pango.register_app_font_file(font_path))
    assert_true(fm.add_app_font_file(font_path))

    let ctx = fm.create_context()
    let desc = @Pango.FontDescription::from_string("DejaVu Sans 16")
    let font = fm.load_font(ctx, desc).unwrap()
    let (xs, ys) = font.hb_scale()
    assert_true(xs > 0 && ys > 0)
    // DejaVu Sans has horizontal ascender/descender in OpenType tables; cap/x-height are optional Int?.
    let asc = font.hb_metric(@Pango.hb_tag_horizontal_ascender)
    assert_true(asc is Some(_))
    assert_true(asc.unwrap() > 0)
    let _cap : Int32? = font.hb_cap_height()
    let _xh : Int32? = font.hb_x_height()

    // Also test register_app_font_bytes with a real TTF loaded via Gio.File.
    let f = @Gio.File::new_for_path(font_path)
    let font_bytes : Ref[Bytes] = { val: Bytes::make(0, b'\x00'), }
    @LinuxRuntime.try_run_async(async fn() raise @LinuxRuntime.GError {
      font_bytes.val = f.load_contents_async()
    })
    assert_true(font_bytes.val.length() > 1000)
    assert_true(@Pango.register_app_font_bytes(font_bytes.val))

    // Layout shaping -> LayoutLine::runs, LayoutIter::run_readonly, GlyphString per-glyph readback
    let layout = @Pango.Layout::new(ctx)
    layout.set_font_description(Some(desc))
    layout.set_text("Hello", -1)
    let lines = layout.lines()
    assert_eq(lines.length(), 1)
    let runs = lines[0].runs()
    assert_true(runs.length() >= 1)
    let gs = runs[0].glyphs().unwrap()
    assert_eq(gs.num_glyphs(), 5)
    let glyphs = gs.glyphs()
    assert_eq(glyphs.length(), 5)
    for i in 0..<5 {
      let (gid, w, _xo, _yo, cluster_start) = gs.glyph_at(i).unwrap()
      assert_true(gid > 0U)
      assert_true(w > 0)
      assert_true(cluster_start)
      assert_eq(gs.log_cluster_at(i), Some(i))
    }
    assert_true(gs.glyph_at(99) is None)

    let iter = layout.iter()
    let iter_run = iter.run_readonly().unwrap()
    let item = iter_run.item().unwrap()
    assert_eq(item.offset(), 0)
    assert_eq(item.length(), 5)
    assert_eq(item.num_chars(), 5)
    let item_font = item.font().unwrap()
    let (fxs, fys) = item_font.hb_scale()
    assert_true(fxs > 0 && fys > 0)
  }

  scope()
  assert_eq(@LinuxRuntime.live_boxed(), before_box)
  assert_eq(@LinuxRuntime.live_gobjects(), before_obj)
}

///|
test "pango: P4-1 1-FFI-hop Layout/Context batched text & line measurement, 0 leaks" {
  let before_obj = @LinuxRuntime.live_gobjects()
  let before_box = @LinuxRuntime.live_boxed()

  fn scope() -> Unit raise {
    let fm = match @Pango.FontMap::new_ft2() {
      Some(m) => m
      None => return
    }
    let ctx = fm.create_context()
    let desc = @Pango.FontDescription::from_string("Sans 14")

    // 1. Layout::measure_metrics & Layout::measure_lines on wrapped multi-line text
    let layout = @Pango.Layout::new(ctx)
    layout.set_font_description(Some(desc))
    layout.set_width(80 * 1024)
    layout.set_wrap(@Pango.WrapMode::WordChar)
    layout.set_text("Hello world from MoonBit fast Pango measurement", -1)

    let (w, h, asc, desc_px) = layout.measure_metrics()
    assert_true(w > 0.0)
    assert_true(h > 0.0)
    assert_true(asc > 0.0)
    assert_true(desc_px >= 0.0)

    let tm = layout.measure_text_metrics()
    assert_eq(tm.width, w)
    assert_eq(tm.height, h)
    assert_true(tm.line_count >= 2)

    let line_metrics = layout.measure_lines()
    assert_eq(line_metrics.length(), tm.line_count)
    for lm in line_metrics {
      assert_true(lm.width > 0.0)
      assert_true(lm.height > 0.0)
      assert_true(lm.ascent > 0.0)
      assert_true(lm.length > 0)
    }

    // 2. Context::measure_text (1 FFI hop, no MoonBit Layout wrapper)
    let (sw, sh, sasc, sdesc) = ctx.measure_text("MoonBit", font=desc)
    assert_true(sw > 0.0)
    assert_true(sh > 0.0)
    assert_true(sasc > 0.0)
    assert_true(sdesc >= 0.0)

    // 3. Context::measure_text_batch (N strings in 1 FFI hop)
    let batch = ctx.measure_text_batch(
      ["A", "MoonBit", "Hello world from MoonBit fast Pango measurement"],
      font=desc,
      max_width=80.0,
    )
    assert_eq(batch.length(), 3)
    assert_true(batch[0].width > 0.0)
    assert_true(batch[1].width > batch[0].width)
    assert_eq(batch[2].line_count, tm.line_count)
    assert_eq(batch[2].width, tm.width)
    assert_eq(batch[2].height, tm.height)
    assert_eq(ctx.measure_text_batch([]).length(), 0)
  }

  scope()
  assert_eq(@LinuxRuntime.live_boxed(), before_box)
  assert_eq(@LinuxRuntime.live_gobjects(), before_obj)
}

///|
test "pango: P4-3 Scoped-GIL multi-thread batch shaper parity, pool reuse, and 0 leaks" {
  let before_obj = @LinuxRuntime.live_gobjects()
  let before_box = @LinuxRuntime.live_boxed()
  let before_cls = @LinuxRuntime.live_closures()

  fn scope() -> Unit raise {
    assert_true(@Pango.parallel_shaper_thread_count() >= 1)
    assert_eq(@Pango.pango_measure_text_batch_parallel([]).length(), 0)

    let fm = match @Pango.FontMap::new_ft2() {
      Some(m) => m
      None => return
    }
    let ctx = fm.create_context()
    let desc = @Pango.FontDescription::from_string("Sans 13")

    // Build a 64-string batch mixing short, wrapped multi-line, punctuation, and UTF-8
    let texts : Array[String] = []
    for i in 0..<64 {
      if i % 4 == 0 {
        texts.push("Item #\{i}")
      } else if i % 4 == 1 {
        texts.push(
          "Wrapped paragraph #\{i}: MoonBit parallel Pango batch shaper under Scoped GIL",
        )
      } else if i % 4 == 2 {
        texts.push("Café naïve résumé #\{i}")
      } else {
        texts.push("")
      }
    }

    // 1. Parity check: Context::measure_text_batch_parallel (4 threads) == single-threaded
    let seq = ctx.measure_text_batch(texts, font=desc, max_width=120.0)
    let par = ctx.measure_text_batch_parallel(
      texts,
      font=desc,
      max_width=120.0,
      threads=4,
    )
    assert_eq(par.length(), seq.length())
    for i in 0..<seq.length() {
      assert_eq(par[i], seq[i])
    }

    // 2. Standalone pango_measure_text_batch_parallel (per-worker PangoCairoFontMap
    //    reuse across repeated calls + active GIL source)
    let sub = @LinuxRuntime.on_timeout(100, fn() { () }, once=true)
    let p1 = @Pango.pango_measure_text_batch_parallel(
      texts,
      font=desc,
      max_width=120.0,
      threads=4,
      dpi=96.0,
    )
    let p2 = @Pango.pango_measure_text_batch_parallel(
      texts,
      font=desc,
      max_width=120.0,
      threads=4,
      dpi=96.0,
    )
    sub.cancel()
    assert_eq(p1.length(), 64)
    assert_eq(p2.length(), 64)
    for i in 0..<64 {
      assert_eq(p1[i], p2[i])
      if !texts[i].is_empty() {
        assert_true(p1[i].width > 0.0)
        assert_true(p1[i].height > 0.0)
      }
    }
  }

  scope()
  assert_eq(@LinuxRuntime.live_boxed(), before_box)
  assert_eq(@LinuxRuntime.live_gobjects(), before_obj)
  assert_eq(@LinuxRuntime.live_closures(), before_cls)
}
