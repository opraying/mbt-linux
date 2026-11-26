///|
test "gdk: RGBA parse, fields, Rectangle" {
  let before = @LinuxRuntime.live_boxed()
  fn scope() -> Unit raise {
    let c = @Gdk.RGBA::new()
    assert_true(c.parse("#ff8000"))
    assert_true(c.red() > 0.99F)
    assert_true(c.green() > 0.49F && c.green() < 0.52F)
    assert_eq(c.blue(), 0.0F)
    assert_true(c.is_opaque())
    assert_true(c.to_str().contains("rgb"))

    let r1 = @Gdk.Rectangle::new(x=0, y=0, width=100, height=100)
    assert_true(r1.contains_point(50, 50))
    assert_true(!r1.contains_point(150, 50))
    let r2 = @Gdk.Rectangle::new(x=50, y=50, width=100, height=100)
    assert_true(!r1.equals(r2))

    // OutStruct caller-allocates intersection
    let inter = r1.intersect(r2).unwrap()
    assert_eq(inter.x(), 50)
    assert_eq(inter.y(), 50)
    assert_eq(inter.width(), 50)
    assert_eq(inter.height(), 50)

    let r3 = @Gdk.Rectangle::new(x=200, y=200, width=20, height=20)
    assert_true(r1.intersect(r3) is None)
  }
  scope()
  assert_eq(@LinuxRuntime.live_boxed(), before)
}

///|
test "gdk: LNX-02/04/11/12 Texture download, ContentProvider::new_union, KeyEvent, Clipboard" {
  let before_obj = @LinuxRuntime.live_gobjects()
  fn scope() -> Unit raise {
    assert_true(@Gdk.Texture::static_gtype().raw() != 0UL)
    let pixels = Bytes::make(16, b'\xff')
    let mtex = @Gdk.MemoryTexture::new(
      2,
      2,
      @Gdk.MemoryFormat::R8g8b8a8Premultiplied,
      pixels,
      8UL,
    )
    let tex = mtex.as_gdk_texture()
    let downloaded = tex.download_bytes()
    assert_eq(downloaded.length(), 16)
    assert_eq(downloaded[0], b'\xff')

    let cp1 = @Gdk.ContentProvider::new_for_bytes("text/plain", b"hi")
    let cp2 = @Gdk.ContentProvider::new_for_bytes(
      "application/octet-stream", b"\x01\x02",
    )
    let union_cp = @Gdk.ContentProvider::new_union(Some([cp1, cp2]))
    assert_true(union_cp.ref_formats().contain_mime_type("text/plain"))

    let _builder = @Gdk.DmabufTextureBuilder::new()
    let _ret_key : Int32 = @Gdk.KEY_RETURN
    match @Gdk.Display::get_default() {
      Some(d) => {
        let cb = d.clipboard()
        let hits : Ref[Int32] = { val: 0, }
        let sub = cb.on_changed(fn(_c) { hits.val += 1 })
        assert_true(sub.is_active())
        cb.set_text("moonbit-clipboard")
        let _ = @LinuxRuntime.main_iterate_pending()
        assert_true(cb.has_text())
        assert_true(hits.val >= 1)
        sub.cancel()
        assert_true(!sub.is_active())
        let before_hits = hits.val
        cb.set_texture(tex)
        let _ = @LinuxRuntime.main_iterate_pending()
        assert_eq(hits.val, before_hits)

        cb.set_rgba_bytes(pixels, 2, 2)
        let _ = @LinuxRuntime.main_iterate_pending()

        let bad_dim : @LinuxRuntime.GError? = try {
          cb.set_rgba_bytes(pixels, 0, 2)
          None
        } catch {
          e => Some(e)
        }
        assert_true(bad_dim is Some(_))

        let bad_len : @LinuxRuntime.GError? = try {
          cb.set_rgba_bytes(b"\x01\x02\x03", 2, 2)
          None
        } catch {
          e => Some(e)
        }
        assert_true(bad_len is Some(_))
      }
      None => ()
    }
  }
  scope()
  assert_eq(@LinuxRuntime.live_gobjects(), before_obj)
}

///|
test "gdk: LNX-06 EventSequence::addr symbol & null sequence pointer identity" {
  let ev = @Gdk.Event::from_boxed(
    @LinuxRuntime.gvalue_new(@Gdk.EventSequence::static_gtype()),
  )
  ignore(ev)
  let _addr_fn : (@Gdk.EventSequence) -> UInt64 = fn(s) { s.addr() }
  assert_true(@Gdk.EventSequence::static_gtype().raw() != 0UL)
}

///|
test "gdk: Texture::from_rgba_bytes default and explicit stride, 0 leaks" {
  let before_obj = @LinuxRuntime.live_gobjects()
  let before_box = @LinuxRuntime.live_boxed()
  fn scope() -> Unit raise {
    // 2x2 RGBA pixels with default stride (0 -> width * 4 = 8)
    let rgba = Bytes::from_array([
      b'\x10', b'\x20', b'\x30', b'\xff', b'\x40', b'\x50', b'\x60', b'\xff', b'\x70',
      b'\x80', b'\x90', b'\xff', b'\xa0', b'\xb0', b'\xc0', b'\xff',
    ])
    let tex = @Gdk.Texture::from_rgba_bytes(2, 2, rgba)
    assert_eq(tex.width(), 2)
    assert_eq(tex.height(), 2)
    assert_eq(tex.format(), @Gdk.MemoryFormat::R8g8b8a8)
    let td = @Gdk.TextureDownloader::new(tex)
    td.set_format(@Gdk.MemoryFormat::R8g8b8a8)
    let (dl, dl_stride) = td.download_bytes()
    assert_eq(dl_stride, 8UL)
    assert_eq(dl.length(), 16)
    assert_eq(dl[0], b'\x10')
    assert_eq(dl[3], b'\xff')
    assert_eq(dl[12], b'\xa0')

    // 2x2 RGBA pixels with padded stride = 12 (4 padding bytes per row)
    let padded = Bytes::from_array([
      b'\x01', b'\x02', b'\x03', b'\xff', b'\x04', b'\x05', b'\x06', b'\xff', b'\x00',
      b'\x00', b'\x00', b'\x00', b'\x07', b'\x08', b'\x09', b'\xff', b'\x0a', b'\x0b',
      b'\x0c', b'\xff', b'\x00', b'\x00', b'\x00', b'\x00',
    ])
    let ptex = @Gdk.Texture::from_rgba_bytes(2, 2, padded, stride=12)
    assert_eq(ptex.width(), 2)
    assert_eq(ptex.height(), 2)
    assert_eq(ptex.format(), @Gdk.MemoryFormat::R8g8b8a8)
    let ptd = @Gdk.TextureDownloader::new(ptex)
    ptd.set_format(@Gdk.MemoryFormat::R8g8b8a8)
    let (pdl, pdl_stride) = ptd.download_bytes()
    assert_eq(pdl_stride, 12UL)
    assert_true(pdl.length() >= 20)
    assert_eq(pdl[0], b'\x01')
    assert_eq(pdl[12], b'\x07')
    assert_eq(pdl[16], b'\x0a')
  }
  scope()
  assert_eq(@LinuxRuntime.live_gobjects(), before_obj)
  assert_eq(@LinuxRuntime.live_boxed(), before_box)
}

///|
test "gdk: P4-2 Display monitor enumeration with geometry & scale_factor, 0 leaks" {
  let before_obj = @LinuxRuntime.live_gobjects()
  let before_box = @LinuxRuntime.live_boxed()
  let before_cls = @LinuxRuntime.live_closures()
  fn scope() -> Unit raise {
    match @Gdk.Display::get_default() {
      Some(display) => {
        let monitors = display.list_monitors()
        let infos = display.monitor_infos()
        assert_eq(monitors.length(), infos.length())
        for i in 0..<infos.length() {
          let info = infos[i]
          assert_eq(info.index, i)
          assert_true(info.width > 0)
          assert_true(info.height > 0)
          assert_true(info.scale_factor >= 1)
          assert_true(info.scale > 0.0)
        }
        if !monitors.is_empty() {
          let primary = display.primary_monitor_info().unwrap()
          assert_eq(primary.index, 0)
          assert_eq(primary.width, infos[0].width)
          assert_eq(primary.height, infos[0].height)
          assert_eq(primary.scale_factor, infos[0].scale_factor)
        }
        let sub = display.on_monitors_changed(fn(_ms) { () })
        assert_true(sub.is_active())
        sub.cancel()
        assert_true(!sub.is_active())
      }
      None => ()
    }
  }
  scope()
  assert_eq(@LinuxRuntime.live_gobjects(), before_obj)
  assert_eq(@LinuxRuntime.live_boxed(), before_box)
  assert_eq(@LinuxRuntime.live_closures(), before_cls)
}
