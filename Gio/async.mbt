///|
/// MoonBit `async fn` bridge for `g_file_load_contents_async` / `_finish`,
/// whose `(gchar** contents, gsize* length, gchar** etag_out)` multi-out
/// signature is bridged directly to MoonBit `Bytes`. Other `*_async` /
/// `*_finish` pairs in `Gio`, `Gdk`, and `Gtk` are generated automatically.

///|
#borrow(file, cancel)
extern "C" fn c_gio_file_load_contents_start(
  file : @GtkRuntime.GObjectHandle,
  cancel : @GtkRuntime.GObjectHandle,
  cb_addr : UInt64,
  user_data : UInt64,
) -> Unit = "mbt_gio_file_load_contents_start"

///|
#borrow(file, res)
extern "C" fn c_gio_file_load_contents_finish(
  file : @GtkRuntime.GObjectHandle,
  res : @GtkRuntime.GObjectHandle,
) -> Bytes = "mbt_gio_file_load_contents_finish"

///|
/// Asynchronously load all bytes of `self`. Suspends until Gio finishes on its
/// worker pool; cancels `cancellable` automatically if the coroutine is cancelled.
pub async fn File::load_contents_async(
  self : File,
  cancellable? : Cancellable,
) -> Bytes raise @GtkRuntime.GError {
  let file_h = @GtkRuntime.IsGObject::as_gobject(self)
  let cancel_h = @GtkRuntime.gobject_or_none(
    cancellable.map(fn(c) { @GtkRuntime.IsGObject::as_gobject(c) }),
  )
  let box_ = @GtkRuntime.GioAsyncBox::new()
  c_gio_file_load_contents_start(
    file_h,
    cancel_h,
    box_.callback_addr(),
    box_.retain_userdata(),
  )
  @GtkRuntime.keep_alive_gobject(file_h)
  @GtkRuntime.keep_alive_gobject(cancel_h)
  let res = match cancellable {
    Some(c) => box_.wait(cancellable=@GtkRuntime.IsGObject::as_gobject(c))
    None => box_.wait()
  }
  let data = c_gio_file_load_contents_finish(file_h, res)
  @GtkRuntime.keep_alive_gobject(file_h)
  @GtkRuntime.keep_alive_gobject(res)
  @GtkRuntime.check_gerror()
  data
}
