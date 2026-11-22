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

///|
/// Export a D-Bus interface described by `interface_info` on `self` at
/// `object_path` using closures for method calls and optional property getters/setters.
pub fn DBusConnection::export_interface(
  self : DBusConnection,
  object_path : String,
  interface_info : DBusInterfaceInfo,
  on_method_call : (
    DBusConnection,
    String,
    String,
    String,
    String,
    @GLib.Variant,
    DBusMethodInvocation,
  ) -> Unit,
  on_get_property? : (DBusConnection, String, String, String, String) -> @GLib.Variant?,
  on_set_property? : (
    DBusConnection,
    String,
    String,
    String,
    String,
    @GLib.Variant,
  ) -> Bool,
) -> UInt raise @LinuxRuntime.GError {
  let method_closure = @GObject.Closure::new(fn(args) {
    if args.length() >= 7 {
      match (args[0].object(), args[5].variant(), args[6].object()) {
        (Some(co), Some(params), Some(io)) =>
          match (DBusConnection::cast(co), DBusMethodInvocation::cast(io)) {
            (Some(conn), Some(inv)) =>
              on_method_call(
                conn,
                args[1].string().unwrap_or(""),
                args[2].string().unwrap_or(""),
                args[3].string().unwrap_or(""),
                args[4].string().unwrap_or(""),
                params,
                inv,
              )
            _ => ()
          }
        _ => ()
      }
    }
    None
  })
  let get_closure = on_get_property.map(fn(cb) {
    @GObject.Closure::new(fn(args) {
      if args.length() >= 5 {
        match args[0].object() {
          Some(co) =>
            match DBusConnection::cast(co) {
              Some(conn) => {
                let res = cb(
                  conn,
                  args[1].string().unwrap_or(""),
                  args[2].string().unwrap_or(""),
                  args[3].string().unwrap_or(""),
                  args[4].string().unwrap_or(""),
                )
                return Some(@GObject.Value::from_variant(res))
              }
              None => ()
            }
          None => ()
        }
      }
      None
    })
  })
  let set_closure = on_set_property.map(fn(cb) {
    @GObject.Closure::new(fn(args) {
      if args.length() >= 6 {
        match (args[0].object(), args[5].variant()) {
          (Some(co), Some(val)) =>
            match DBusConnection::cast(co) {
              Some(conn) => {
                let ok = cb(
                  conn,
                  args[1].string().unwrap_or(""),
                  args[2].string().unwrap_or(""),
                  args[3].string().unwrap_or(""),
                  args[4].string().unwrap_or(""),
                  val,
                )
                return Some(@GObject.Value::from_bool(ok))
              }
              None => ()
            }
          _ => ()
        }
      }
      Some(@GObject.Value::from_bool(false))
    })
  })
  self.register_object_with_closures(
    object_path,
    interface_info,
    method_call_closure=method_closure,
    get_property_closure?=get_closure,
    set_property_closure?=set_closure,
  )
}

///|
/// Parse XML introspection text and export `interface_name` at `object_path`.
pub fn DBusConnection::export_xml_interface(
  self : DBusConnection,
  object_path : String,
  introspection_xml : String,
  interface_name : String,
  on_method_call : (
    DBusConnection,
    String,
    String,
    String,
    String,
    @GLib.Variant,
    DBusMethodInvocation,
  ) -> Unit,
  on_get_property? : (DBusConnection, String, String, String, String) -> @GLib.Variant?,
  on_set_property? : (
    DBusConnection,
    String,
    String,
    String,
    String,
    @GLib.Variant,
  ) -> Bool,
) -> UInt raise @LinuxRuntime.GError {
  let node = DBusNodeInfo::new_for_xml(introspection_xml)
  match node.lookup_interface(interface_name) {
    Some(iface) =>
      self.export_interface(
        object_path,
        iface,
        on_method_call,
        on_get_property?,
        on_set_property?,
      )
    None =>
      raise @LinuxRuntime.GError::new(
        "g-dbus-error",
        0,
        "D-Bus interface '\{interface_name}' not found in XML",
      )
  }
}
