///|
/// - **Overlay**: stdlib-traits
///
/// Hand-written Typed helpers for `Gio` (never overwritten by `LinuxTools`).

///|
/// Run the application's main loop (`g_application_run(app, 0, NULL)`).
pub fn Application::run(self : Application) -> Int32 {
  @LinuxRuntime.application_run(self)
}

///|
/// Number of items in `self`.
pub fn ListModel::length(self : ListModel) -> Int32 {
  self.n_items().reinterpret_as_int()
}

///|
/// `true` when `self` has no items.
pub fn ListModel::is_empty(self : ListModel) -> Bool {
  self.n_items() == 0U
}

///|
/// Index an item (`model[i]`) safely; returns `None` when out of bounds.
#alias("_[_]")
pub fn ListModel::at(self : ListModel, index : Int32) -> @GObject.Object? {
  if index < 0 {
    None
  } else {
    self.get_object(index.reinterpret_as_uint())
  }
}

///|
/// Lazy `Iter` over items of `self`.
pub fn ListModel::iter(self : ListModel) -> Iter[@GObject.Object] {
  let n = self.n_items()
  let mut i = 0U
  Iter(
    fn() {
      while i < n {
        let cur = i
        i = i + 1U
        match self.get_object(cur) {
          Some(obj) => return Some(obj)
          None => ()
        }
      }
      None
    },
    size_hint=n.reinterpret_as_int(),
  )
}

///|
/// Lazy `Iter[T]` over items of `self`, filtering/downcasting each element to `T`.
pub fn[T : @LinuxRuntime.GObjectClass] ListModel::iter_as(
  self : ListModel,
) -> Iter[T] {
  ListModelOf::from_model(self).iter()
}

///|
/// Typed wrapper over a `Gio.ListModel` whose items downcast to `T`.
pub struct ListModelOf[T] {
  priv model : ListModel
  priv _phantom : ((T) -> Unit)?
}

///|
/// Wrap an existing `Gio.ListModel` as a typed `ListModelOf[T]`.
pub fn[T] ListModelOf::new(model : ListModel) -> ListModelOf[T] {
  { model, _phantom: None, }
}

///|
/// Wrap any `IsListModel` implementor as a typed `ListModelOf[T]`.
pub fn[T, M : IsListModel] ListModelOf::from_model(model : M) -> ListModelOf[T] {
  { model: model.as_gio_list_model(), _phantom: None, }
}

///|
/// Borrow the underlying untyped `Gio.ListModel`.
pub fn[T] ListModelOf::as_model(self : ListModelOf[T]) -> ListModel {
  ignore(self._phantom)
  self.model
}

///|
/// Number of items in `self`.
pub fn[T] ListModelOf::length(self : ListModelOf[T]) -> Int32 {
  self.model.length()
}

///|
/// `true` when `self` has no items.
pub fn[T] ListModelOf::is_empty(self : ListModelOf[T]) -> Bool {
  self.model.is_empty()
}

///|
/// Index an item (`model[i]`) safely and downcast to `T`.
#alias("_[_]")
pub fn[T : @LinuxRuntime.GObjectClass] ListModelOf::at(
  self : ListModelOf[T],
  index : Int32,
) -> T? {
  match self.model.at(index) {
    Some(obj) => @LinuxRuntime.cast(obj)
    None => None
  }
}

///|
/// Lazy `Iter[T]` over items of `self`.
pub fn[T : @LinuxRuntime.GObjectClass] ListModelOf::iter(
  self : ListModelOf[T],
) -> Iter[T] {
  let n = self.model.n_items()
  let mut i = 0U
  Iter(
    fn() {
      while i < n {
        let cur = i
        i = i + 1U
        match self.model.get_object(cur) {
          Some(obj) =>
            match @LinuxRuntime.cast(obj) {
              Some(typed) => return Some(typed)
              None => ()
            }
          None => ()
        }
      }
      None
    },
    size_hint=n.reinterpret_as_int(),
  )
}

///|
/// Typed wrapper over `Gio.ListStore` holding items of `GObjectClass` `T`.
pub struct ListStoreOf[T] {
  priv store : ListStore
  priv _phantom : ((T) -> Unit)?
}

///|
/// Create an empty `ListStoreOf[T]` using `T::static_gtype()`.
pub fn[T : @LinuxRuntime.GObjectClass] ListStoreOf::new() -> ListStoreOf[T] {
  { store: ListStore::new(T::static_gtype()), _phantom: None, }
}

///|
/// Wrap an existing `Gio.ListStore` as a typed `ListStoreOf[T]`.
pub fn[T] ListStoreOf::from_store(store : ListStore) -> ListStoreOf[T] {
  { store, _phantom: None, }
}

///|
/// Borrow the underlying untyped `Gio.ListStore`.
pub fn[T] ListStoreOf::as_store(self : ListStoreOf[T]) -> ListStore {
  ignore(self._phantom)
  self.store
}

///|
/// View `self` as a typed `ListModelOf[T]`.
pub fn[T] ListStoreOf::as_model(self : ListStoreOf[T]) -> ListModelOf[T] {
  ListModelOf::new(self.store.as_gio_list_model())
}

///|
/// Append `item` to the end of `self`.
pub fn[T : @GObject.IsObject] ListStoreOf::append(
  self : ListStoreOf[T],
  item : T,
) -> Unit {
  self.store.append(item)
}

///|
/// Insert `item` at `position`.
pub fn[T : @GObject.IsObject] ListStoreOf::insert(
  self : ListStoreOf[T],
  position : UInt32,
  item : T,
) -> Unit {
  self.store.insert(position, item)
}

///|
/// Remove the item at `position`.
pub fn[T] ListStoreOf::remove(self : ListStoreOf[T], position : UInt32) -> Unit {
  self.store.remove(position)
}

///|
/// Remove all items from `self`.
pub fn[T] ListStoreOf::remove_all(self : ListStoreOf[T]) -> Unit {
  self.store.remove_all()
}

///|
/// Number of items in `self`.
pub fn[T] ListStoreOf::length(self : ListStoreOf[T]) -> Int32 {
  self.store.length()
}

///|
/// `true` when `self` has no items.
pub fn[T] ListStoreOf::is_empty(self : ListStoreOf[T]) -> Bool {
  self.store.is_empty()
}

///|
/// Index an item (`store[i]`) safely and downcast to `T`.
#alias("_[_]")
pub fn[T : @LinuxRuntime.GObjectClass] ListStoreOf::at(
  self : ListStoreOf[T],
  index : Int32,
) -> T? {
  self.as_model().at(index)
}

///|
/// Lazy `Iter[T]` over items of `self`.
pub fn[T : @LinuxRuntime.GObjectClass] ListStoreOf::iter(
  self : ListStoreOf[T],
) -> Iter[T] {
  self.as_model().iter()
}

///|
#borrow(stream_h, buf, cancel_h)
extern "C" fn c_gio_input_stream_read_into(
  stream_h : @LinuxRuntime.GObjectHandle,
  buf : FixedArray[Byte],
  offset : Int32,
  max_len : Int32,
  cancel_h : @LinuxRuntime.GObjectHandle,
) -> Int64 = "mbt_gio_input_stream_read_into"

///|
/// Synchronously read up to `max_len` (default `buf.length() - offset`) bytes
/// directly into `buf` starting at `offset` with zero extra buffer copies.
pub fn read_into_fixed(
  stream : &IsInputStream,
  buf : FixedArray[Byte],
  offset~ : Int32 = 0,
  max_len? : Int32,
  cancellable? : &IsCancellable,
) -> Int32 raise @LinuxRuntime.GError {
  if offset < 0 || offset >= buf.length() {
    return 0
  }
  let eff_len = match max_len {
    Some(n) => n
    None => buf.length() - offset
  }
  if eff_len <= 0 {
    return 0
  }
  let stream_h = stream.as_gio_input_stream().as_gobject()
  let cancel_h = @LinuxRuntime.gobject_or_none(
    cancellable.map(fn(c) { @LinuxRuntime.IsGObject::as_gobject(c) }),
  )
  let n = c_gio_input_stream_read_into(stream_h, buf, offset, eff_len, cancel_h)
  @LinuxRuntime.keep_alive_gobject(stream_h)
  @LinuxRuntime.keep_alive_fixed_bytes(buf)
  @LinuxRuntime.keep_alive_gobject(cancel_h)
  @LinuxRuntime.check_gerror()
  n.to_int()
}

///|
/// Synchronously read directly into a pre-allocated `FixedArray[Byte]`
/// starting at `offset` (up to `max_len`, defaulting to the remaining capacity).
pub fn InputStream::read_into(
  self : InputStream,
  buf : FixedArray[Byte],
  offset~ : Int32 = 0,
  max_len? : Int32,
  cancellable? : &IsCancellable,
) -> Int32 raise @LinuxRuntime.GError {
  read_into_fixed(self, buf, offset~, max_len?, cancellable?)
}

///|
/// Synchronously read directly into a pre-allocated `FixedArray[Byte]`
/// starting at `offset` (up to `max_len`, defaulting to the remaining capacity).
pub fn FileInputStream::read_into(
  self : FileInputStream,
  buf : FixedArray[Byte],
  offset~ : Int32 = 0,
  max_len? : Int32,
  cancellable? : &IsCancellable,
) -> Int32 raise @LinuxRuntime.GError {
  read_into_fixed(self, buf, offset~, max_len?, cancellable?)
}

///|
/// Number of items in `self`.
pub fn ListStore::length(self : ListStore) -> Int32 {
  self.as_gio_list_model().length()
}

///|
/// `true` when `self` has no items.
pub fn ListStore::is_empty(self : ListStore) -> Bool {
  self.as_gio_list_model().is_empty()
}

///|
/// Index an item (`store[i]`) safely; returns `None` when out of bounds.
#alias("_[_]")
pub fn ListStore::at(self : ListStore, index : Int32) -> @GObject.Object? {
  self.as_gio_list_model().at(index)
}

///|
/// Lazy `Iter` over items of `self`.
pub fn ListStore::iter(self : ListStore) -> Iter[@GObject.Object] {
  self.as_gio_list_model().iter()
}

///|
/// Connect to `GSettings::changed` (or `changed::<key>` when `key` is provided),
/// returning the raw signal handler ID (`0UL` on failure).
pub fn Settings::on_changed(
  self : Settings,
  key? : String,
  f : (Settings, String) -> Unit,
  after~ : Bool = false,
) -> UInt64 {
  self.connect_changed(f, detail?=key, after~).raw()
}

///|
/// Subscribe to `GSettings::changed` (or `changed::<key>` when `key` is provided),
/// returning a cancellable `@LinuxRuntime.Subscription`.
pub fn Settings::subscribe_changed(
  self : Settings,
  key? : String,
  f : (Settings, String) -> Unit,
  after~ : Bool = false,
) -> @LinuxRuntime.Subscription {
  self.connect_changed(f, detail?=key, after~).to_subscription(self)
}

///|
/// Read boolean setting `key` (alias of `get_boolean`).
pub fn Settings::get_bool(self : Settings, key : String) -> Bool {
  self.get_boolean(key)
}

///|
/// Store boolean setting `key` (alias of `set_boolean`).
pub fn Settings::set_bool(self : Settings, key : String, value : Bool) -> Bool {
  self.set_boolean(key, value)
}

///|
/// Read setting `key` as an algebraic `@GLib.VariantView`.
pub fn Settings::get_view(self : Settings, key : String) -> @GLib.VariantView {
  self.get_value(key).view()
}

///|
/// Read user-overridden value for `key` as a `@GLib.VariantView`, or `None` when
/// the schema default is active.
pub fn Settings::get_user_view(
  self : Settings,
  key : String,
) -> @GLib.VariantView? {
  self.get_user_value(key).map(fn(v) { v.view() })
}

///|
/// Store any `@GLib.ToVariant` value into setting `key`.
pub fn[T : @GLib.ToVariant] Settings::set_variant(
  self : Settings,
  key : String,
  value : T,
) -> Bool {
  self.set_value(key, value.to_variant())
}

///|
/// Bind setting `key` to `property` on `target` using idiomatic boolean flags.
pub fn Settings::bind_prop(
  self : Settings,
  key : String,
  target : &@GObject.IsObject,
  property : String,
  get_only~ : Bool = false,
  set_only~ : Bool = false,
  no_sensitivity~ : Bool = false,
  invert_boolean~ : Bool = false,
) -> Unit {
  let mut flags = SettingsBindFlags::default()
  if get_only {
    flags = flags | SettingsBindFlags::get()
  }
  if set_only {
    flags = flags | SettingsBindFlags::set()
  }
  if no_sensitivity {
    flags = flags | SettingsBindFlags::no_sensitivity()
  }
  if invert_boolean {
    flags = flags | SettingsBindFlags::invert_boolean()
  }
  self.bind(key, target, property, flags~)
}

///|
/// `@io.BinaryReader` bridge over a `Gio.InputStream`.
pub struct GioStreamReader {
  priv stream : InputStream
  priv ctrl : @io.BinaryReaderController
}

///|
/// Wrap any `Gio.IsInputStream` implementor as an `@io.BinaryReader`.
pub fn[S : IsInputStream] GioStreamReader::new(stream : S) -> GioStreamReader {
  { stream: stream.as_gio_input_stream(), ctrl: @io.BinaryReaderController(), }
}

///|
/// Borrow the underlying `Gio.InputStream`.
pub fn GioStreamReader::stream(self : GioStreamReader) -> InputStream {
  self.stream
}

///|
pub impl @io.BinaryReader for GioStreamReader

///|
impl @io.BinaryReaderImpl for GioStreamReader with fn name(_self) {
  "@Gio.GioStreamReader"
}

///|
impl @io.BinaryReaderImpl for GioStreamReader with fn get_controller(self) {
  self.ctrl
}

///|
impl @io.BinaryReaderImpl for GioStreamReader with fn raw_read_impl(
  self,
  buf,
  offset~,
  max_len~,
) {
  if max_len <= 0 {
    return 0
  }
  let chunk = self.stream.read_bytes_async(max_len.to_uint64())
  let n = chunk.length()
  if n > 0 {
    buf.blit_from_bytes(offset, chunk, 0, n)
  }
  n
}

///|
pub extend GioStreamReader with @io.BinaryReader::{
  read_into,
  read,
  read_at_least,
  peek,
  peek_at_least,
  read_exactly,
  drop_exactly,
  peek_exactly,
  read_all,
  drop_all,
  read_until,
  peek_until,
}

///|
/// `@io.BinaryWriter` bridge over a `Gio.OutputStream`.
pub struct GioStreamWriter {
  priv stream : OutputStream
  priv ctrl : @io.BinaryWriterController
}

///|
/// Wrap any `Gio.IsOutputStream` implementor as an `@io.BinaryWriter`.
pub fn[S : IsOutputStream] GioStreamWriter::new(stream : S) -> GioStreamWriter {
  { stream: stream.as_gio_output_stream(), ctrl: @io.BinaryWriterController(), }
}

///|
/// Borrow the underlying `Gio.OutputStream`.
pub fn GioStreamWriter::stream(self : GioStreamWriter) -> OutputStream {
  self.stream
}

///|
pub impl @io.BinaryWriter for GioStreamWriter

///|
impl @io.BinaryWriterImpl for GioStreamWriter with fn name(_self) {
  "@Gio.GioStreamWriter"
}

///|
impl @io.BinaryWriterImpl for GioStreamWriter with fn get_controller(self) {
  self.ctrl
}

///|
impl @io.BinaryWriterImpl for GioStreamWriter with fn raw_write_impl(
  self,
  buf,
  offset~,
  len~,
) {
  if len <= 0 {
    return 0
  }
  let self_h = self.stream.as_gio_output_stream().0
  let arg_0 = @LinuxRuntime.gbytes_from_bytes_view(buf[offset:offset + len])
  let arg_2 = @LinuxRuntime.new_cancellable()
  let box_ = @LinuxRuntime.GioAsyncBox::new()
  defer @LinuxRuntime.keep_alive_gobject(self_h)
  defer @LinuxRuntime.keep_alive_boxed(arg_0)
  defer @LinuxRuntime.keep_alive_gobject(arg_2)
  c_g_output_stream_write_bytes_async_async_start_OutputStream(
    self_h,
    arg_0,
    0,
    arg_2,
    box_.callback_addr(),
    box_.retain_userdata(),
  )
  let res = box_.wait(cancellable=arg_2)
  defer @LinuxRuntime.keep_alive_gobject(res)
  let raw = c_g_output_stream_write_bytes_finish_async_finish_OutputStream(
    self_h, res,
  )
  @LinuxRuntime.check_gerror()
  raw.to_int()
}

///|
impl @io.BinaryWriterImpl for GioStreamWriter with fn flush_partial_data(self) {
  ignore(self.stream.flush_async())
}

///|
pub extend GioStreamWriter with @io.BinaryWriter::{
  write,
  write_reader,
  flush_partial_data,
}
