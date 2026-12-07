///|
/// - **Overlay**: raii-async
///
/// MoonBit `async fn` bridge for `g_file_load_contents_async` / `_finish`,
/// whose `(gchar** contents, gsize* length, gchar** etag_out)` multi-out
/// signature is bridged directly to MoonBit `Bytes`. Other `*_async` /
/// `*_finish` pairs in `Gio`, `Gdk`, and `Gtk` are generated automatically.

///|
#borrow(file, cancel)
extern "C" fn c_gio_file_load_contents_start(
  file : @LinuxRuntime.GObjectHandle,
  cancel : @LinuxRuntime.GObjectHandle,
  cb_addr : UInt64,
  user_data : UInt64,
) -> Int32 = "mbt_gio_file_load_contents_start"

///|
#borrow(file, res)
extern "C" fn c_gio_file_load_contents_finish(
  file : @LinuxRuntime.GObjectHandle,
  res : @LinuxRuntime.GObjectHandle,
) -> Bytes = "mbt_gio_file_load_contents_finish"

///|
/// Asynchronously load all bytes of `self`. Suspends until Gio finishes on its
/// worker pool; cancels `cancellable` automatically if the coroutine is cancelled.
pub async fn File::load_contents_async(
  self : File,
  cancellable? : &IsCancellable,
) -> Bytes raise @LinuxRuntime.GError {
  let file_h = @LinuxRuntime.IsGObject::as_gobject(self)
  let cancel_h = match cancellable {
    Some(c) => @LinuxRuntime.IsGObject::as_gobject(c)
    None => @LinuxRuntime.new_cancellable()
  }
  let box_ = @LinuxRuntime.GioAsyncBox::new()
  let started = c_gio_file_load_contents_start(
    file_h,
    cancel_h,
    box_.callback_addr(),
    box_.retain_userdata(),
  )
  @LinuxRuntime.keep_alive_gobject(file_h)
  @LinuxRuntime.keep_alive_gobject(cancel_h)
  if started == 0 {
    raise @LinuxRuntime.GError::new(
      "g-io-error-quark", 0, "invalid or null GFile handle",
    )
  }
  let res = box_.wait(cancellable=cancel_h)
  let data = c_gio_file_load_contents_finish(file_h, res)
  @LinuxRuntime.keep_alive_gobject(file_h)
  @LinuxRuntime.keep_alive_gobject(res)
  @LinuxRuntime.check_gerror()
  data
}
