///|
test "cairo: enums and flags" {
  assert_true(@Cairo.Status::Success.to_raw() == 0)
  assert_true(@Cairo.Format::Argb32.to_raw() == 0)
  assert_true(@Cairo.Operator::Over.to_raw() == 2)
}

///|
test "cairo: LNX-06 Surface::create_image, Context, Matrix, Pattern, pixels, PNG" {
  let before = @LinuxRuntime.live_boxed()
  fn scope() -> Unit raise {
    let surf = @Cairo.create_image_surface(@Cairo.Format::Argb32, 32, 24)
    assert_eq(surf.width(), 32)
    assert_eq(surf.height(), 24)
    assert_true(surf.stride() >= 32 * 4)

    let ctx = @Cairo.Context::from_surface(surf)
    ctx.set_operator(@Cairo.Operator::Source)
    ctx.set_source_rgba(1.0, 0.0, 0.0, 1.0)
    ctx.paint()

    // Gradient pattern + curve + clip + matrix + group
    let pat = @Cairo.Pattern::linear_gradient(0.0, 0.0, 32.0, 24.0)
    pat.add_color_stop_rgba(0.0, 0.0, 1.0, 0.0, 1.0)
    pat.add_color_stop_rgb(1.0, 0.0, 0.0, 1.0)

    let rad = @Cairo.Pattern::radial_gradient(16.0, 12.0, 1.0, 16.0, 12.0, 10.0)
    rad.add_color_stop_rgba(0.0, 1.0, 1.0, 1.0, 0.5)

    ctx.save()
    ctx.set_matrix(@Cairo.Matrix::translate(1.0, 2.0))
    let m = ctx.get_matrix()
    assert_eq(m.x0, 1.0)
    assert_eq(m.y0, 2.0)
    ctx.transform(@Cairo.Matrix::rotate(0.5))
    ctx.identity_matrix()

    ctx.new_sub_path()
    ctx.move_to(2.0, 2.0)
    ctx.curve_to(6.0, 2.0, 10.0, 8.0, 12.0, 12.0)
    ctx.rel_curve_to(2.0, 0.0, 4.0, 2.0, 4.0, 4.0)
    ctx.arc_negative(16.0, 12.0, 4.0, 3.14, 0.0)
    ctx.clip_preserve()
    ctx.set_fill_rule(@Cairo.FillRule::EvenOdd)
    ctx.set_line_cap(@Cairo.LineCap::Round)
    ctx.set_line_join(@Cairo.LineJoin::Round)
    ctx.set_dash([4.0, 2.0], offset=1.0)
    ctx.set_source_pattern(pat)
    ctx.stroke()
    ctx.reset_clip()
    ctx.restore()

    ctx.push_group()
    ctx.set_source_surface(surf, x=0.0, y=0.0)
    ctx.paint_with_alpha(0.5)
    ctx.pop_group_to_source()
    ctx.mask_surface(surf, x=0.0, y=0.0)

    surf.flush()
    let bytes = surf.data_bytes()
    assert_eq(bytes.length(), surf.stride() * 24)
    let buf = FixedArray::make(surf.stride() * 24, b'\x00')
    let copied = surf.copy_pixels_to(buf)
    assert_eq(copied, surf.stride() * 24)

    let st = surf.write_png("/tmp/mbt-cairo-test.png")
    assert_eq(st, @Cairo.Status::Success)
  }
  scope()
  assert_eq(@LinuxRuntime.live_boxed(), before)
}

///|
test "cairo: Surface::write_pixels, mark_dirty, write_png under active GIL source" {
  let before_box = @LinuxRuntime.live_boxed()
  let before_cls = @LinuxRuntime.live_closures()
  fn scope() -> Unit raise {
    let surf = @Cairo.Surface::create_image(@Cairo.Format::Argb32, 4, 3)
    let stride = surf.stride()
    let total = stride * 3
    assert_eq(surf.write_pixels(b""), 0)

    // Partial pixel upload (bounded by buffer length)
    let partial = Bytes::makei(8, fn(i) { (i + 1).to_byte() })
    assert_eq(surf.write_pixels(partial), 8)

    // Oversized pixel upload (clamped to stride * height, never overflows)
    let oversized = Bytes::makei(total + 64, fn(i) { ((i * 7 + 3) & 0xff).to_byte() })
    let written = surf.write_pixels(oversized)
    assert_eq(written, total)
    surf.mark_dirty()

    let readback = surf.data_bytes()
    assert_eq(readback.length(), total)
    for i in 0..<total {
      assert_eq(readback[i], oversized[i])
    }

    // Exercise write_png with an active GIL source (linux_gil_sources > 0)
    let fired : Ref[Bool] = { val: false }
    let sub = @LinuxRuntime.on_timeout(50, fn() { fired.val = true }, once=true)
    let st = surf.write_png("/tmp/mbt-cairo-write-pixels.png")
    assert_eq(st, @Cairo.Status::Success)
    sub.cancel()
    assert_true(!fired.val)
  }
  scope()
  assert_eq(@LinuxRuntime.live_boxed(), before_box)
  assert_eq(@LinuxRuntime.live_closures(), before_cls)
}

///|
test "cairo: Surface::create_for_data (default stride, padded stride, bounds, GC safety)" {
  let before_box = @LinuxRuntime.live_boxed()
  fn make_owned_from_ephemeral() -> (@Cairo.Surface, Bytes) {
    let w = 4
    let h = 3
    let stride = w * 4
    let pixels = Bytes::makei(stride * h, fn(i) { ((i * 13 + 5) & 0xff).to_byte() })
    let surf = @Cairo.Surface::create_for_data(
      pixels,
      @Cairo.Format::Argb32.to_raw(),
      w,
      h,
    )
    (surf, pixels)
  }
  fn scope() -> Unit raise {
    // 1. Default stride + Bytes lifetime independence
    let (surf, expected) = make_owned_from_ephemeral()
    assert_eq(surf.width(), 4)
    assert_eq(surf.height(), 3)
    assert_eq(surf.stride(), 16)
    let readback = surf.data_bytes()
    assert_eq(readback.length(), expected.length())
    for i in 0..<expected.length() {
      assert_eq(readback[i], expected[i])
    }

    // Paint onto another surface via set_source_surface
    let dst = @Cairo.Surface::create_image(@Cairo.Format::Argb32, 4, 3)
    let ctx = @Cairo.Context::from_surface(dst)
    ctx.set_operator(@Cairo.Operator::Source)
    ctx.set_source_surface(surf, x=0.0, y=0.0)
    ctx.paint()
    assert_eq(dst.data_bytes(), expected)

    // 2. Custom padded stride (width=3, height=2, stride=16 > 12)
    let padded_stride = 16
    let padded = Bytes::makei(padded_stride * 2, fn(i) { ((i + 0x20) & 0xff).to_byte() })
    let psurf = @Cairo.Surface::create_for_data(
      padded,
      @Cairo.Format::Argb32.to_raw(),
      3,
      2,
      stride=padded_stride,
    )
    assert_eq(psurf.width(), 3)
    assert_eq(psurf.height(), 2)
    assert_eq(psurf.stride(), padded_stride)
    assert_eq(psurf.data_bytes(), padded)

    // 3. Invalid bounds / too-short buffer / invalid stride -> safe null surface
    let bad_short = @Cairo.Surface::create_for_data(
      b"\x01\x02\x03\x04",
      @Cairo.Format::Argb32.to_raw(),
      4,
      3,
    )
    assert_eq(bad_short.width(), 0)
    let bad_stride = @Cairo.Surface::create_for_data(
      padded,
      @Cairo.Format::Argb32.to_raw(),
      4,
      2,
      stride=8,
    )
    assert_eq(bad_stride.width(), 0)
    let bad_dims = @Cairo.Surface::create_for_data(
      padded,
      @Cairo.Format::Argb32.to_raw(),
      0,
      2,
    )
    assert_eq(bad_dims.width(), 0)
  }
  scope()
  assert_eq(@LinuxRuntime.live_boxed(), before_box)
}
