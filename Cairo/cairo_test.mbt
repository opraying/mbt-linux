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
