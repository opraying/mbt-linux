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
    let oversized = Bytes::makei(total + 64, fn(i) {
      ((i * 7 + 3) & 0xff).to_byte()
    })
    let written = surf.write_pixels(oversized)
    assert_eq(written, total)
    surf.mark_dirty()

    let readback = surf.data_bytes()
    assert_eq(readback.length(), total)
    for i in 0..<total {
      assert_eq(readback[i], oversized[i])
    }

    // Exercise write_png with an active GIL source (linux_gil_sources > 0)
    let fired : Ref[Bool] = { val: false, }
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
    let pixels = Bytes::makei(stride * h, fn(i) {
      ((i * 13 + 5) & 0xff).to_byte()
    })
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
    let padded = Bytes::makei(padded_stride * 2, fn(i) {
      ((i + 0x20) & 0xff).to_byte()
    })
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

///|
test "cairo: P4-1 direct RGBA8/BGRA8 upload and batched 2D draw command-list replay, 0 leaks" {
  let before_box = @LinuxRuntime.live_boxed()
  fn scope() -> Unit raise {
    // 1. Direct straight RGBA8 -> Cairo ARGB32 premultiplied upload
    // Pixel 0: opaque red [255, 0, 0, 255] -> LE ARGB32 bytes [0, 0, 255, 255]
    // Pixel 1: 50% green [0, 200, 0, 128] -> premul g ~= 100 -> [0, 100, 0, 128]
    let rgba = Bytes::from_array([
      b'\xff', b'\x00', b'\x00', b'\xff', b'\x00', b'\xc8', b'\x00', b'\x80',
    ])
    let s1 = @Cairo.Surface::from_rgba8(rgba, 2, 1)
    assert_eq(s1.width(), 2)
    assert_eq(s1.height(), 1)
    let px1 = s1.data_bytes()
    assert_eq(px1[0], b'\x00') // B
    assert_eq(px1[1], b'\x00') // G
    assert_eq(px1[2], b'\xff') // R
    assert_eq(px1[3], b'\xff') // A
    assert_eq(px1[4], b'\x00') // B
    assert_true(px1[5].to_int() >= 99 && px1[5].to_int() <= 101) // premul G
    assert_eq(px1[6], b'\x00') // R
    assert_eq(px1[7], b'\x80') // A

    // 2. Direct premultiplied BGRA8 upload into existing surface (memcpy fast path)
    let bgra = Bytes::from_array([
      b'\x11', b'\x22', b'\x33', b'\xff', b'\x44', b'\x55', b'\x66', b'\xff',
    ])
    let s2 = @Cairo.Surface::create_image(@Cairo.Format::Argb32, 2, 1)
    let written = s2.upload_bgra8(bgra, 2, 1)
    assert_eq(written, 8)
    let px2 = s2.data_bytes()
    for i in 0..<8 {
      assert_eq(px2[i], bgra[i])
    }

    // 3. Re-upload straight RGBA8 in-place onto s2
    assert_eq(s2.upload_rgba8(rgba, 2, 1, premultiplied=false), 8)
    let px2b = s2.data_bytes()
    assert_eq(px2b[2], b'\xff')
    assert_eq(px2b[3], b'\xff')

    // 4. Batched 2D DrawCommandList replay in 1 FFI call
    let canvas = @Cairo.Surface::create_image(@Cairo.Format::Argb32, 32, 32)
    let cr = @Cairo.Context::from_surface(canvas)
    let batch = @Cairo.DrawCommandList::new()
    batch.set_operator(@Cairo.Operator::Source)
    batch.fill_rect(0.0, 0.0, 32.0, 32.0, 0.0, 0.0, 0.0, a=1.0)
    batch.set_operator(@Cairo.Operator::Over)
    batch.save()
    batch.clip_rect(0.0, 0.0, 16.0, 32.0)
    batch.fill_rect(0.0, 0.0, 32.0, 32.0, 1.0, 0.0, 0.0, a=1.0) // clipped to x < 16
    batch.restore()
    batch.fill_rounded_rect(18.0, 2.0, 12.0, 12.0, 3.0, 0.0, 1.0, 0.0)
    batch.stroke_rect(1.0, 1.0, 10.0, 10.0, 1.0, 1.0, 1.0, 1.0)
    batch.stroke_rounded_rect(18.0, 18.0, 10.0, 10.0, 2.0, 1.0, 0.0, 0.0, 1.0)
    batch.set_line_cap_join(@Cairo.LineCap::Round, @Cairo.LineJoin::Round)
    batch.line(2.0, 28.0, 30.0, 28.0, 2.0, 1.0, 1.0, 0.0)
    batch.fill_circle(8.0, 24.0, 3.0, 0.0, 1.0, 1.0)
    batch.stroke_circle(24.0, 24.0, 3.0, 1.0, 1.0, 0.0, 1.0)
    batch.push_alpha_group()
    batch.fill_linear_gradient_rect(
      0.0,
      16.0,
      16.0,
      16.0,
      0.0,
      16.0,
      16.0,
      16.0,
      [
        @Cairo.GradientStop::new(0.0, 0.0, 0.0, 1.0),
        @Cairo.GradientStop::new(1.0, 1.0, 1.0, 1.0),
      ],
      radius=2.0,
    )
    batch.pop_alpha_group(0.5)
    // Inline 1x1 blue RGBA8 pixel blit at (28, 2, 2, 2)
    let blue_px = Bytes::from_array([b'\x00', b'\x00', b'\xff', b'\xff'])
    batch.blit_rgba8(28.0, 2.0, 2.0, 2.0, 1, 1, blue_px)
    // Inline 1x1 green BGRA8 pixel blit at (28, 6, 2, 2)
    let green_bgra = Bytes::from_array([b'\x00', b'\xff', b'\x00', b'\xff'])
    batch.blit_bgra8(28.0, 6.0, 2.0, 2.0, 1, 1, green_bgra)

    let expected_cmds = batch.command_count()
    let executed = cr.replay_batch(batch)
    assert_eq(executed, expected_cmds)

    let out = canvas.data_bytes()
    let stride = canvas.stride()
    // Pixel (6, 6) inside clip_rect: red -> LE ARGB32 [B=0, G=0, R=255, A=255]
    let off_red = 6 * stride + 6 * 4
    assert_eq(out[off_red + 0], b'\x00')
    assert_eq(out[off_red + 2], b'\xff')
    assert_eq(out[off_red + 3], b'\xff')
    // Pixel (29, 3) blitted from blue_px: [B=255, G=0, R=0, A=255]
    let off_blue = 3 * stride + 29 * 4
    assert_eq(out[off_blue + 0], b'\xff')
    assert_eq(out[off_blue + 2], b'\x00')
    assert_eq(out[off_blue + 3], b'\xff')
    // Pixel (29, 7) blitted from green_bgra: [B=0, G=255, R=0, A=255]
    let off_green = 7 * stride + 29 * 4
    assert_eq(out[off_green + 0], b'\x00')
    assert_eq(out[off_green + 1], b'\xff')
    assert_eq(out[off_green + 2], b'\x00')

    // Truncated / unknown opcode command list must fail safely (-1)
    assert_eq(cr.replay_draw_commands(b"\x10\x01\x02"), -1)
    assert_eq(cr.replay_draw_commands(b"\xff"), -1)
    assert_eq(cr.replay_draw_commands(b""), 0)

    batch.clear()
    assert_eq(batch.command_count(), 0)
    assert_eq(batch.byte_length(), 0)
  }
  scope()
  assert_eq(@LinuxRuntime.live_boxed(), before_box)
}

///|
test "cairo: Stage 3 Context::with_save & Context::with_group RAII, 0 leaks" {
  let before_box = @LinuxRuntime.live_boxed()
  fn scope() -> Unit raise {
    let surf = @Cairo.Surface::create_image(@Cairo.Format::Argb32, 16, 16)
    let cr = @Cairo.Context::from_surface(surf)
    cr.set_line_width(3.0)
    let inner : Int32 = cr.with_save(fn(c) {
      c.set_line_width(9.0)
      c.translate(2.0, 4.0)
      99
    })
    assert_eq(inner, 99)

    let pat = cr.with_group(fn(c) {
      c.set_source_rgba(0.2, 0.4, 0.8, 1.0)
      c.rectangle(0.0, 0.0, 8.0, 8.0)
      c.fill()
    })
    cr.set_source_pattern(pat)
    cr.paint()

    // Error propagation still pops save & group cleanly
    let err : String? = try {
      let _ : @Cairo.Pattern = cr.with_group(fn(_c) raise { fail("boom") })
      None
    } catch {
      e => Some(e.to_string())
    }
    assert_true(err is Some(_))
  }
  scope()
  assert_eq(@LinuxRuntime.live_boxed(), before_box)
}

///|
test "cairo: Region::create, create_rectangle, union_rectangle, and 0 leaks" {
  let before_box = @LinuxRuntime.live_boxed()
  fn scope() -> Unit raise {
    assert_true(@Cairo.Region::static_gtype().raw() != 0UL)

    // 1. Empty region (WindowPointerEvents::None equivalent)
    let empty = @Cairo.Region::create()
    assert_true(empty.as_boxed().addr() != 0UL)
    assert_eq(empty.status(), @Cairo.Status::Success)
    assert_true(empty.is_empty())
    assert_eq(empty.num_rectangles(), 0)
    assert_true(!empty.contains_point(0, 0))

    // 2. Single-rectangle region via Region::create_rectangle
    let r0 = @Cairo.RectangleInt::new(x=10, y=20, width=30, height=40)
    let single = @Cairo.Region::create_rectangle(r0)
    assert_true(single.as_boxed().addr() != 0UL)
    assert_eq(single.status(), @Cairo.Status::Success)
    assert_true(!single.is_empty())
    assert_eq(single.num_rectangles(), 1)
    assert_true(single.contains_point(10, 20))
    assert_true(single.contains_point(39, 59))
    assert_true(!single.contains_point(40, 60))

    // 3. Multi-rectangle union (WindowPointerEvents::Painted equivalent)
    let reg = @Cairo.Region::create()
    reg.union_rectangle(@Cairo.RectangleInt::new(x=0, y=0, width=10, height=10))
    assert_eq(reg.status(), @Cairo.Status::Success)
    assert_true(!reg.is_empty())
    assert_eq(reg.num_rectangles(), 1)
    assert_true(reg.contains_point(5, 5))
    assert_true(!reg.contains_point(15, 5))

    // Disjoint rectangle -> 2 rectangles
    reg.union_rectangle(
      @Cairo.RectangleInt::new(x=20, y=20, width=12, height=8),
    )
    assert_eq(reg.num_rectangles(), 2)
    assert_true(reg.contains_point(25, 24))
    assert_true(!reg.contains_point(15, 15))

    // Adjacent rectangle coalesces horizontally with (0, 0, 10, 10) -> still 2 rectangles
    reg.union_rectangle(
      @Cairo.RectangleInt::new(x=10, y=0, width=10, height=10),
    )
    assert_eq(reg.num_rectangles(), 2)
    assert_true(reg.contains_point(15, 5))

    // Native Cairo semantics: zero-area rectangles are a no-op
    reg.union_rectangle(
      @Cairo.RectangleInt::new(x=50, y=50, width=0, height=10),
    )
    reg.union_rectangle(
      @Cairo.RectangleInt::new(x=50, y=50, width=10, height=0),
    )
    assert_eq(reg.status(), @Cairo.Status::Success)
    assert_eq(reg.num_rectangles(), 2)
    assert_true(!reg.contains_point(50, 50))
  }
  scope()
  assert_eq(@LinuxRuntime.live_boxed(), before_box)
}
