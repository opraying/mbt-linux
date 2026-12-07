///|
test "cairo-wb: upload w*4 overflow guard and array length bounds" {
  let before_box = @LinuxRuntime.live_boxed()
  fn scope() -> Unit raise {
    let surf = Surface::create_image(Format::Argb32, 4, 4)
    let cr = Context::from_surface(surf)
    let sh = surf.as_boxed()
    let ch = cr.as_boxed()

    // 1. Signed 32-bit overflow: w = 0x40000001 (1073741825) -> w * 4 would wrap
    //    to 4 in int32_t; must be rejected safely without UB or OOB read.
    let tiny = Bytes::make(32, b'\xff')
    assert_eq(surf.upload_rgba8(tiny, 1073741825, 1), 0)
    assert_eq(surf.upload_rgba8(tiny, 1073741825, 2), 0)
    assert_eq(surf.upload_bgra8(tiny, 1073741825, 2), 0)
    assert_eq(surf.upload_rgba8(tiny, 2, 2, src_stride=-8), 0)
    let bad_s = Surface::from_rgba8(tiny, 1073741825, 1)
    assert_eq(bad_s.width(), 0)

    // 2. copy_pixels_to with dst_len > array length must clamp to array length
    let dst : FixedArray[Byte] = FixedArray::make(8, b'\x00')
    let copied = c_cairo_image_surface_copy_pixels_to(sh, dst, 999999)
    assert_eq(copied, 8)
    assert_eq(c_cairo_image_surface_copy_pixels_to(sh, dst, -4), 0)

    // 3. Undersized out6 arrays for get_matrix / matrix_init_rotate must not write OOB
    let short_m : FixedArray[Double] = FixedArray::make(3, 123.0)
    c_cairo_get_matrix(ch, short_m)
    assert_eq(short_m[0], 123.0)
    c_cairo_matrix_init_rotate(1.0, short_m)
    assert_eq(short_m[0], 123.0)

    // 4. set_dash with n > dashes.length() or negative n must not read OOB
    let dashes : FixedArray[Double] = [4.0, 2.0]
    c_cairo_set_dash(ch, dashes, 9999, 0.0)
    c_cairo_set_dash(ch, dashes, -3, 0.0)
    c_cairo_set_dash(ch, dashes, 0, 0.0)
  }

  scope()
  @LinuxRuntime.drain_deferred_releases()
  assert_eq(@LinuxRuntime.live_boxed(), before_box)
}
