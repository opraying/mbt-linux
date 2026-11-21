///|
test "gio: File paths, Menu, ListStore, SimpleAction, Application" {
  let before_obj = @GtkRuntime.live_gobjects()
  let before_cls = @GtkRuntime.live_closures()

  fn scope() -> Unit raise {
    let f = @Gio.File::new_for_path("/tmp/mbt-linux-nonexistent-file")
    assert_eq(f.get_basename(), Some("mbt-linux-nonexistent-file"))
    assert_eq(f.get_path(), Some("/tmp/mbt-linux-nonexistent-file"))
    assert_true(!f.query_exists())

    // Opening a nonexistent file raises GError cleanly.
    let err : @GtkRuntime.GError? = try {
      let _ = f.read()
      None
    } catch {
      e => Some(e)
    }
    assert_true(err is Some(_))

    // ListStore implements ListModel (trait method promotion + GObject upcast).
    let store = @Gio.ListStore::new(@GObject.Object::static_gtype())
    let changed : Ref[Int] = { val: 0 }
    let sig_id = store.connect_items_changed(fn(_m, _pos, _rm, added) {
      changed.val += added.reinterpret_as_int()
    })
    let item1 = @Gio.SimpleAction::new("one")
    let item2 = @Gio.SimpleAction::new("two")
    store.append(item1)
    store.append(item2)
    assert_eq(store.get_n_items(), 2U)
    assert_eq(changed.val, 2)
    let got = store.get_object(1U).unwrap()
    let act : @Gio.SimpleAction? = @GtkRuntime.cast(got)
    assert_true(act is Some(_))
    assert_eq(act.unwrap().get_name(), "two")
    // Indexing & Iter[Object] on ListStore / ListModel
    assert_eq(store.length(), 2)
    assert_true(!store.is_empty())
    assert_true(store[0] is Some(_))
    assert_true(store[99] is None)
    let names : Array[String] = []
    for obj in store.iter() {
      let a : @Gio.SimpleAction = @GtkRuntime.cast(obj).unwrap()
      names.push(a.get_name())
    }
    assert_eq(names, ["one", "two"])
    @GtkRuntime.disconnect(store, sig_id)

    // SimpleAction activate signal
    let activated : Ref[Int] = { val: 0 }
    let sid2 = item1.connect_activate(fn(_a, _v) { activated.val += 1 })
    item1.activate()
    assert_eq(activated.val, 1)
    @GtkRuntime.disconnect(item1, sid2)

    // ApplicationFlags bitfield + BitOr operator
    let flags = @Gio.ApplicationFlags::default_flags()
    assert_true(flags.is_empty())
    let combined = @Gio.ApplicationFlags::handles_open() |
      @Gio.ApplicationFlags::handles_command_line()
    assert_true(combined.contains(@Gio.ApplicationFlags::handles_open()))
    assert_true(combined.contains(@Gio.ApplicationFlags::handles_command_line()))
    let app = @Gio.Application::new(application_id="org.opraying.linux.test")
    assert_eq(app.get_application_id(), Some("org.opraying.linux.test"))
  }

  scope()
  assert_eq(@GtkRuntime.live_closures(), before_cls)
  assert_eq(@GtkRuntime.live_gobjects(), before_obj)
}

///|
test "gio: ListStoreOf[T], lazy Iter, InputStream::read_into (zero-copy FixedArray), 0 leaks" {
  let before_obj = @GtkRuntime.live_gobjects()
  let before_cls = @GtkRuntime.live_closures()

  fn scope() -> Unit raise {
    // 1. Typed ListStoreOf[SimpleAction]
    let store : @Gio.ListStoreOf[@Gio.SimpleAction] = @Gio.ListStoreOf::new()
    store.append(@Gio.SimpleAction::new("alpha"))
    store.append(@Gio.SimpleAction::new("beta"))
    store.append(@Gio.SimpleAction::new("gamma"))
    assert_eq(store.length(), 3)
    assert_true(!store.is_empty())
    assert_eq(store[0].unwrap().get_name(), "alpha")
    assert_true(store[9] is None)
    let first_name = store.iter().take(1).map(fn(a) { a.get_name() }).collect()
    assert_eq(first_name, ["alpha"])

    // 2. InputStream::read_into zero-copy FixedArray[Byte]
    let tmp = "/tmp/mbt-linux-gio-read-into.bin"
    let f = @Gio.File::new_for_path(tmp)
    let out = f.replace(None, false, flags=@Gio.FileCreateFlags::replace_destination())
    let payload : Bytes = b"HelloZeroCopy!"
    let written = out.as_gio_output_stream().write(payload)
    assert_eq(written, payload.length().to_int64())
    ignore(out.close())

    let fin = f.read()
    let buf : FixedArray[Byte] = FixedArray::make(20, b'\x00')
    let n1 = fin.as_gio_input_stream().read_into(buf, offset=2, max_len=5)
    assert_eq(n1, 5)
    let n2 = fin.read_into(buf, offset=7)
    assert_eq(n2, payload.length() - 5)
    assert_eq(buf[0], b'\x00')
    assert_eq(buf[1], b'\x00')
    for i in 0..<payload.length() {
      assert_eq(buf[2 + i], payload[i])
    }
    ignore(fin.close())
    ignore(f.delete())
  }

  scope()
  assert_eq(@GtkRuntime.live_closures(), before_cls)
  assert_eq(@GtkRuntime.live_gobjects(), before_obj)
}

///|
test "gio: custom SubclassBuilder implementing GListModel + lazy iter + items-changed" {
  let before_obj = @GtkRuntime.live_gobjects()
  let backing : Map[UInt64, Array[String]] = Map([])

  let gtype = @GtkRuntime.SubclassBuilder::new(
      "MbtTestCustomListModel",
      @GObject.Object::static_gtype(),
    )
    .implement_list_model(
      @Gio.SimpleAction::static_gtype(),
      fn(obj) {
        match backing.get(obj.addr()) {
          Some(xs) => xs.length().reinterpret_as_uint()
          None => 0U
        }
      },
      fn(obj, pos) {
        match backing.get(obj.addr()) {
          Some(xs) => {
            let i = pos.reinterpret_as_int()
            if i >= 0 && i < xs.length() {
              Some(@GtkRuntime.IsGObject::as_gobject(@Gio.SimpleAction::new(xs[i])))
            } else {
              None
            }
          }
          None => None
        }
      },
    )
    .on_finalize(fn(addr) { backing.remove(addr) })
    .register()

  let before_cls = @GtkRuntime.live_closures()

  fn scope() -> Unit raise {
    let raw = @GtkRuntime.new_object(gtype).unwrap()
    backing.set(raw.addr(), ["act-0", "act-1", "act-2"])
    let model : @Gio.ListModel = @GtkRuntime.cast(raw).unwrap()
    assert_eq(model.length(), 3)

    let changed : Ref[(UInt, UInt, UInt)] = { val: (0U, 0U, 0U) }
    let sid = model.connect_items_changed(fn(_m, pos, rm, add) {
      changed.val = (pos, rm, add)
    })

    let names = model.iter().take(2).map(fn(o) {
      let a : @Gio.SimpleAction = @GtkRuntime.cast(o).unwrap()
      a.get_name()
    }).collect()
    assert_eq(names, ["act-0", "act-1"])

    backing.get(raw.addr()).unwrap().push("act-3")
    @GtkRuntime.list_model_items_changed(model, 3U, 0U, 1U)
    assert_eq(changed.val, (3U, 0U, 1U))
    assert_eq(model.length(), 4)
    @GtkRuntime.disconnect(model, sid)
  }

  scope()
  assert_eq(@GtkRuntime.live_closures(), before_cls)
  assert_eq(@GtkRuntime.live_gobjects(), before_obj)
}

///|
test "gio async: with_timeout_ms auto-cancels InputStream::read_bytes_async via implicit GCancellable" {
  let before_obj = @GtkRuntime.live_gobjects()
  let before_cls = @GtkRuntime.live_closures()
  let timed_out : Ref[Bool] = { val: false }

  @GtkRuntime.run_async_with_glib(async fn() {
    let listener = @Gio.SocketListener::new()
    let port = listener.add_any_inet_port()
    let client = @Gio.SocketClient::new()
    let conn = client.connect_to_host_async("127.0.0.1", port)
    let stream = conn.get_input_stream()
    let res = @GtkRuntime.with_timeout_ms(30, async fn() {
      ignore(stream.read_bytes_async(64UL, 0))
      true
    })
    timed_out.val = res is None
    ignore(conn.close())
    listener.close()
    @GtkRuntime.sleep_ms(15)
  })

  assert_true(timed_out.val)
  @GtkRuntime.pump_glib_events_ms(0)
  assert_eq(@GtkRuntime.live_closures(), before_cls)
  assert_eq(@GtkRuntime.live_gobjects(), before_obj)
}
