///|
test "pango-wb: LayoutIter::run returns None + batch array bounds" {
  let before_obj = @LinuxRuntime.live_gobjects()
  let before_box = @LinuxRuntime.live_boxed()

  fn scope() -> Unit raise {
    let fm = match FontMap::new_ft2() {
      Some(m) => m
      None => return
    }
    let ctx = fm.create_context()

    // 1. Empty layout: LayoutIter::run() / run_readonly() MUST return None
    //    (regression test for LINUX-P0-6: NullableHandle returning raw NULL)
    let empty_layout = Layout::new(ctx)
    empty_layout.set_text("", 0)
    let iter = empty_layout.iter()
    assert_true(iter.run() is None)
    assert_true(iter.run_readonly() is None)
    match empty_layout.get_line_readonly(0) {
      Some(line) => {
        let lh = line.as_boxed()
        assert_true(
          @LinuxRuntime.adopt_boxed(c_pango_layout_line_run_at(lh, -1)) is None,
        )
        assert_true(
          @LinuxRuntime.adopt_boxed(c_pango_layout_line_run_at(lh, 999)) is None,
        )
        @LinuxRuntime.keep_alive_boxed(lh)
      }
      None => ()
    }

    // 2. Undersized out buffers in measure_metrics / batch / parallel batch
    let short_d : FixedArray[Double] = FixedArray::make(2, 99.0)
    let short_i : FixedArray[Int32] = FixedArray::make(1, 77)
    assert_eq(
      c_pango_layout_measure_metrics(
        empty_layout.as_gobject(),
        short_d,
        short_i,
      ),
      0,
    )
    assert_eq(short_d[0], 99.0)

    let texts : FixedArray[String] = ["one", "two", "three", "four"]
    let out4_one : FixedArray[Double] = FixedArray::make(4, 0.0)
    let lines_two : FixedArray[Int32] = FixedArray::make(2, 0)
    let null_font = @LinuxRuntime.boxed_or_none(None)
    // count=4 exceeds out4_one capacity (4/4 = 1) -> must clamp to 1 safely
    assert_eq(
      c_pango_context_measure_text_batch(
        ctx.as_gobject(),
        texts,
        null_font,
        -1.0,
        0,
        out4_one,
        lines_two,
        4,
      ),
      1,
    )
    assert_eq(
      c_pango_measure_text_batch_parallel(
        ctx.as_gobject(),
        texts,
        null_font,
        -1.0,
        0,
        2,
        96.0,
        out4_one,
        lines_two,
        4,
      ),
      1,
    )
  }

  scope()
  @LinuxRuntime.drain_deferred_releases()
  assert_eq(@LinuxRuntime.live_boxed(), before_box)
  assert_eq(@LinuxRuntime.live_gobjects(), before_obj)
}
