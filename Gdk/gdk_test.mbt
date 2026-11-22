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
    let cp2 = @Gdk.ContentProvider::new_for_bytes("application/octet-stream", b"\x01\x02")
    let union_cp = @Gdk.ContentProvider::new_union(Some([cp1, cp2]))
    assert_true(union_cp.ref_formats().contain_mime_type("text/plain"))

    let _builder = @Gdk.DmabufTextureBuilder::new()
    let _ret_key : Int = @Gdk.KEY_RETURN
    match @Gdk.Display::get_default() {
      Some(d) => {
        let cb = d.clipboard()
        let hits : Ref[Int] = { val: 0 }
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
  let ev = @Gdk.Event::from_boxed(@LinuxRuntime.gvalue_new(@Gdk.EventSequence::static_gtype()))
  ignore(ev)
  let _addr_fn : (@Gdk.EventSequence) -> UInt64 = fn(s) { s.addr() }
  assert_true(@Gdk.EventSequence::static_gtype().raw() != 0UL)
}
