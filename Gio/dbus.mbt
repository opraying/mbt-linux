///|
/// - **Overlay**: raii-async
///
/// Async D-Bus helpers built over `Gio.DBusConnection` and `@LinuxRuntime.GioAsyncBox`.

///|
#borrow(conn_h, bus_name, object_path, interface_name, method_name, params_h, reply_type_h, fd_list_h, cancel_h)
extern "C" fn c_gio_dbus_call_with_unix_fd_list_start(
  conn_h : @LinuxRuntime.GObjectHandle,
  bus_name : String,
  object_path : String,
  interface_name : String,
  method_name : String,
  params_h : @LinuxRuntime.BoxedHandle,
  reply_type_h : @LinuxRuntime.BoxedHandle,
  flags : UInt32,
  timeout_msec : Int32,
  fd_list_h : @LinuxRuntime.GObjectHandle,
  cancel_h : @LinuxRuntime.GObjectHandle,
  cb_addr : UInt64,
  user_data : UInt64,
) -> Unit = "mbt_gio_dbus_call_with_unix_fd_list_start"

///|
#borrow(conn_h, res_h, out_fd_list)
extern "C" fn c_gio_dbus_call_with_unix_fd_list_finish(
  conn_h : @LinuxRuntime.GObjectHandle,
  res_h : @LinuxRuntime.GObjectHandle,
  out_fd_list : FixedArray[UInt64],
) -> @LinuxRuntime.NullableHandle = "mbt_gio_dbus_call_with_unix_fd_list_finish"

///|
#borrow(cancel)
extern "C" fn c_gio_bus_get_start(
  bus_type : Int32,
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
  flags~ : DBusCallFlags = DBusCallFlags::none(),
  timeout_msec~ : Int32 = -1,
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
/// Invoke a D-Bus method asynchronously with `GUnixFDList` input and output
/// (`g_dbus_connection_call_with_unix_fd_list`).
pub async fn DBusConnection::call_with_unix_fd_list_async(
  self : DBusConnection,
  bus_name : String?,
  object_path : String,
  interface_name : String,
  method_name : String,
  parameters? : @GLib.Variant,
  reply_type? : @GLib.VariantType,
  flags~ : DBusCallFlags = DBusCallFlags::none(),
  timeout_msec~ : Int32 = -1,
  fd_list? : UnixFDList,
  cancellable? : &IsCancellable,
) -> (@GLib.Variant, UnixFDList?) raise @LinuxRuntime.GError {
  let conn_h = self.as_gobject()
  let arg_bus = @LinuxRuntime.string_or_null(bus_name)
  let arg_params = @LinuxRuntime.boxed_or_none(
    parameters.map(fn(v) { v.as_boxed() }),
  )
  let arg_rtype = @LinuxRuntime.boxed_or_none(
    reply_type.map(fn(t) { t.as_boxed() }),
  )
  let arg_fds = @LinuxRuntime.gobject_or_none(
    fd_list.map(fn(l) { l.as_gobject() }),
  )
  let cancel_h = @LinuxRuntime.gobject_or_none(
    cancellable.map(fn(c) { @LinuxRuntime.IsGObject::as_gobject(c) }),
  )
  let box_ = @LinuxRuntime.GioAsyncBox::new()
  c_gio_dbus_call_with_unix_fd_list_start(
    conn_h,
    arg_bus,
    object_path,
    interface_name,
    method_name,
    arg_params,
    arg_rtype,
    flags.raw,
    timeout_msec,
    arg_fds,
    cancel_h,
    box_.callback_addr(),
    box_.retain_userdata(),
  )
  @LinuxRuntime.keep_alive_gobject(conn_h)
  @LinuxRuntime.keep_alive_string(arg_bus)
  @LinuxRuntime.keep_alive_string(object_path)
  @LinuxRuntime.keep_alive_string(interface_name)
  @LinuxRuntime.keep_alive_string(method_name)
  @LinuxRuntime.keep_alive_boxed(arg_params)
  @LinuxRuntime.keep_alive_boxed(arg_rtype)
  @LinuxRuntime.keep_alive_gobject(arg_fds)
  @LinuxRuntime.keep_alive_gobject(cancel_h)
  let res = match cancellable {
    Some(c) => box_.wait(cancellable=@LinuxRuntime.IsGObject::as_gobject(c))
    None => box_.wait()
  }
  let out_fd_list_raw : FixedArray[UInt64] = [0UL]
  let raw_variant = c_gio_dbus_call_with_unix_fd_list_finish(
    conn_h, res, out_fd_list_raw,
  )
  @LinuxRuntime.keep_alive_gobject(conn_h)
  @LinuxRuntime.keep_alive_gobject(res)
  let out_fd_list = @LinuxRuntime.wrap_raw_full(out_fd_list_raw[0]).map(
    UnixFDList::from_gobject,
  )
  @LinuxRuntime.check_gerror()
  let variant = match @LinuxRuntime.adopt_boxed(raw_variant) {
    Some(h) => @GLib.Variant::from_boxed(h)
    None =>
      abort(
        "unexpected NULL from g_dbus_connection_call_with_unix_fd_list_finish",
      )
  }
  (variant, out_fd_list)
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
) -> UInt32 raise @LinuxRuntime.GError {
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
) -> UInt32 raise @LinuxRuntime.GError {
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
