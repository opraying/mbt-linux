///|
/// Hand-written idiomatic helpers for `Gdk` (never overwritten by `LinuxTools`).

///|
#borrow(builder)
extern "C" fn c_gdk_dmabuf_texture_builder_build(
  builder : @LinuxRuntime.GObjectHandle,
) -> @LinuxRuntime.NullableHandle = "mbt_gdk_dmabuf_texture_builder_build"

///|
#borrow(cb, text)
extern "C" fn c_gdk_clipboard_set_text(
  cb : @LinuxRuntime.GObjectHandle,
  text : String,
) -> Unit = "mbt_gdk_clipboard_set_text"

///|
#borrow(cb, tex)
extern "C" fn c_gdk_clipboard_set_texture(
  cb : @LinuxRuntime.GObjectHandle,
  tex : @LinuxRuntime.GObjectHandle,
) -> Unit = "mbt_gdk_clipboard_set_texture"

///|
#borrow(cb, mimes, cancel)
extern "C" fn c_gdk_clipboard_read_start(
  cb : @LinuxRuntime.GObjectHandle,
  mimes : FixedArray[String],
  io_priority : Int,
  cancel : @LinuxRuntime.GObjectHandle,
  cb_addr : UInt64,
  user_data : UInt64,
) -> Unit = "mbt_gdk_clipboard_read_start"

///|
#borrow(cb, res, out_mime)
extern "C" fn c_gdk_clipboard_read_finish(
  cb : @LinuxRuntime.GObjectHandle,
  res : @LinuxRuntime.GObjectHandle,
  out_mime : FixedArray[UInt64],
) -> @LinuxRuntime.NullableHandle = "mbt_gdk_clipboard_read_finish"

///|
/// Build a `Gdk.Texture` from the DMA-BUF parameters configured on `self`.
pub fn DmabufTextureBuilder::build(
  self : DmabufTextureBuilder,
) -> Texture raise @LinuxRuntime.GError {
  let h = self.as_gobject()
  let raw = c_gdk_dmabuf_texture_builder_build(h)
  @LinuxRuntime.keep_alive_gobject(h)
  @LinuxRuntime.check_gerror()
  Texture::from_gobject(@LinuxRuntime.adopt_gobject(raw).unwrap())
}

///|
/// Download the texture's pixels in 8-bit R8G8B8A8 / B8G8R8A8 (`width * height * 4` bytes).
pub fn Texture::download_bytes(self : Texture) -> Bytes {
  let w = self.width()
  let h = self.height()
  if w <= 0 || h <= 0 {
    return Bytes::make(0, b'\x00')
  }
  let stride = w * 4
  let buf = FixedArray::make(stride * h, b'\x00')
  self.download(buf, stride.to_uint64())
  Bytes::from_array(buf)
}

///|
/// Set `text` as the clipboard's current UTF-8 text content.
pub fn Clipboard::set_text(self : Clipboard, text : String) -> Unit {
  let h = self.as_gobject()
  c_gdk_clipboard_set_text(h, text)
  @LinuxRuntime.keep_alive_gobject(h)
  @LinuxRuntime.keep_alive_string(text)
}

///|
/// Set `texture` as the clipboard's current image texture content.
pub fn Clipboard::set_texture(self : Clipboard, texture : &IsTexture) -> Unit {
  let h = self.as_gobject()
  let th = texture.as_gdk_texture().as_gobject()
  c_gdk_clipboard_set_texture(h, th)
  @LinuxRuntime.keep_alive_gobject(h)
  @LinuxRuntime.keep_alive_gobject(th)
}

///|
/// Build a `Gdk.MemoryTexture` from raw 8-bit `R8G8B8A8` pixel bytes
/// (`width * height * 4` bytes, stride `width * 4`) and set it on `self`.
pub fn Clipboard::set_rgba_bytes(
  self : Clipboard,
  rgba : Bytes,
  width : Int,
  height : Int,
) -> Unit raise @LinuxRuntime.GError {
  if width <= 0 || height <= 0 {
    raise @LinuxRuntime.GError::new(
      "gdk-clipboard-error",
      0,
      "Invalid RGBA texture dimensions: \{width}x\{height}",
    )
  }
  let stride = width.to_int64() * 4L
  let expected = stride * height.to_int64()
  if stride > 2147483647L || rgba.length().to_int64() < expected {
    raise @LinuxRuntime.GError::new(
      "gdk-clipboard-error",
      0,
      "RGBA buffer too small: got \{rgba.length()} bytes, expected \{expected}",
    )
  }
  let tex = MemoryTexture::new(
    width,
    height,
    MemoryFormat::R8g8b8a8,
    rgba,
    stride.reinterpret_as_uint64(),
  )
  self.set_texture(tex)
}

///|
/// Asynchronously read the clipboard as an `@Gio.InputStream`, also returning
/// the selected MIME type string.
pub async fn Clipboard::read_async_with_mime(
  self : Clipboard,
  mime_types : Array[String],
  io_priority? : Int = 0,
  cancellable? : &@Gio.IsCancellable,
) -> (@Gio.InputStream, String) raise @LinuxRuntime.GError {
  let h = self.as_gobject()
  let mimes_arr = FixedArray::from_array(mime_types)
  let cancel_h = @LinuxRuntime.gobject_or_none(
    cancellable.map(fn(c) { @LinuxRuntime.IsGObject::as_gobject(c) }),
  )
  let box_ = @LinuxRuntime.GioAsyncBox::new()
  c_gdk_clipboard_read_start(
    h,
    mimes_arr,
    io_priority,
    cancel_h,
    box_.callback_addr(),
    box_.retain_userdata(),
  )
  @LinuxRuntime.keep_alive_gobject(h)
  @LinuxRuntime.keep_alive_gobject(cancel_h)
  let res = match cancellable {
    Some(c) => box_.wait(cancellable=@LinuxRuntime.IsGObject::as_gobject(c))
    None => box_.wait()
  }
  let out_mime : FixedArray[UInt64] = [0UL]
  let raw_stream = c_gdk_clipboard_read_finish(h, res, out_mime)
  @LinuxRuntime.keep_alive_gobject(h)
  @LinuxRuntime.keep_alive_gobject(res)
  @LinuxRuntime.check_gerror()
  let mime = @LinuxRuntime.take_utf8_raw(out_mime[0], free_after=false).unwrap_or("")
  (@Gio.InputStream::from_gobject(@LinuxRuntime.adopt_gobject(raw_stream).unwrap()), mime)
}

///|
/// Compare a `Gdk.KeyEvent`'s keyval against a `Gdk.KEY_*` constant (`Int`).
pub fn KeyEvent::matches_key(self : KeyEvent, key : Int) -> Bool {
  self.keyval().reinterpret_as_int() == key
}

///|
/// Pointer identity of the underlying `GdkEventSequence *`.
pub fn EventSequence::addr(self : EventSequence) -> UInt64 {
  self.as_boxed().addr()
}

///|
/// Return `true` if `self` currently advertises plain UTF-8 or plain text.
pub fn Clipboard::has_text(self : Clipboard) -> Bool {
  let fmts = self.formats()
  fmts.contain_mime_type("text/plain;charset=utf-8") ||
  fmts.contain_mime_type("text/plain")
}

///|
/// Subscribe to `GdkClipboard::changed`, returning a cancellable `Subscription`.
pub fn Clipboard::on_changed(
  self : Clipboard,
  f : (Clipboard) -> Unit,
) -> @LinuxRuntime.Subscription {
  self.connect_changed(f).to_subscription(self)
}

///|
/// Build a `Gdk.Texture` from raw 8-bit `R8G8B8A8` pixel bytes.
/// Computes `stride = width * 4` when `stride <= 0`.
pub fn Texture::from_rgba_bytes(
  width : Int,
  height : Int,
  rgba : Bytes,
  stride? : Int = 0,
) -> Texture {
  let eff_stride = if stride <= 0 { width * 4 } else { stride }
  MemoryTexture::new(
    width,
    height,
    MemoryFormat::R8g8b8a8,
    rgba,
    eff_stride.to_uint64(),
  ).as_gdk_texture()
}
