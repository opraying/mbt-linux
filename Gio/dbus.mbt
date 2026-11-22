///|
/// Async D-Bus helpers built over `Gio.DBusConnection` and `@LinuxRuntime.GioAsyncBox`.

///|
#borrow(cancel)
extern "C" fn c_gio_bus_get_start(
  bus_type : Int,
  cancel : @LinuxRuntime.GObjectHandle,
  cb_addr : UInt64,
  user_data : UInt64,
) -> Unit = "mbt_gio_bus_get_start"

///|
/// Asynchronously obtain a shared `DBusConnection` for `bus_type`
/// (e.g. `BusType::Session` or `BusType::System`).
pub async fn bus_get_async(
  bus_type : BusType,
  cancellable? : &IsCancellable,
) -> DBusConnection raise @LinuxRuntime.GError {
  let cancel_h = @LinuxRuntime.gobject_or_none(
    cancellable.map(fn(c) { @LinuxRuntime.IsGObject::as_gobject(c) }),
  )
  let box_ = @LinuxRuntime.GioAsyncBox::new()
  c_gio_bus_get_start(
    bus_type.to_raw(),
    cancel_h,
    box_.callback_addr(),
    box_.retain_userdata(),
  )
  @LinuxRuntime.keep_alive_gobject(cancel_h)
  let res = match cancellable {
    Some(c) => box_.wait(cancellable=@LinuxRuntime.IsGObject::as_gobject(c))
    None => box_.wait()
  }
  bus_get_finish(AsyncResult::from_gobject(res))
}

///|
/// Invoke a D-Bus method asynchronously with ergonomic defaults for flags and timeout.
pub async fn DBusConnection::call_method_async(
  self : DBusConnection,
  bus_name : String?,
  object_path : String,
  interface_name : String,
  method_name : String,
  parameters? : @GLib.Variant,
  reply_type? : @GLib.VariantType,
  flags? : DBusCallFlags = DBusCallFlags::none(),
  timeout_msec? : Int = -1,
  cancellable? : &IsCancellable,
) -> @GLib.Variant raise @LinuxRuntime.GError {
  self.call_async(
    bus_name,
    object_path,
    interface_name,
    method_name,
    parameters,
    reply_type,
    flags,
    timeout_msec,
    cancellable?,
  )
}
