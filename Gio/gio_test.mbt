///|
test "gio: File paths, Menu, ListStore, SimpleAction, Application" {
  let before_obj = @LinuxRuntime.live_gobjects()
  let before_cls = @LinuxRuntime.live_closures()

  fn scope() -> Unit raise {
    let f = @Gio.File::new_for_path("/tmp/mbt-linux-nonexistent-file")
    assert_eq(f.basename(), Some("mbt-linux-nonexistent-file"))
    assert_eq(f.path(), Some("/tmp/mbt-linux-nonexistent-file"))
    assert_true(!f.query_exists())

    // Opening a nonexistent file raises GError cleanly.
    let err : @LinuxRuntime.GError? = try {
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
    assert_eq(store.n_items(), 2U)
    assert_eq(changed.val, 2)
    let got = store.get_object(1U).unwrap()
    let act : @Gio.SimpleAction? = @LinuxRuntime.cast(got)
    assert_true(act is Some(_))
    assert_eq(act.unwrap().name(), "two")
    // Indexing & Iter[Object] on ListStore / ListModel
    assert_eq(store.length(), 2)
    assert_true(!store.is_empty())
    assert_true(store[0] is Some(_))
    assert_true(store[99] is None)
    let names : Array[String] = []
    for obj in store.iter() {
      let a : @Gio.SimpleAction = @LinuxRuntime.cast(obj).unwrap()
      names.push(a.name())
    }
    assert_eq(names, ["one", "two"])
    @LinuxRuntime.disconnect(store, sig_id)

    // SimpleAction activate signal
    let activated : Ref[Int] = { val: 0 }
    let sid2 = item1.connect_activate(fn(_a, _v) { activated.val += 1 })
    item1.activate(None)
    assert_eq(activated.val, 1)
    @LinuxRuntime.disconnect(item1, sid2)

    // ApplicationFlags bitfield + BitOr operator
    let flags = @Gio.ApplicationFlags::default_flags()
    assert_true(flags.is_empty())
    let combined = @Gio.ApplicationFlags::handles_open() |
      @Gio.ApplicationFlags::handles_command_line()
    assert_true(combined.contains(@Gio.ApplicationFlags::handles_open()))
    assert_true(combined.contains(@Gio.ApplicationFlags::handles_command_line()))
    let app = @Gio.Application::new("org.opraying.linux.test")
    assert_eq(app.application_id(), Some("org.opraying.linux.test"))
  }

  scope()
  assert_eq(@LinuxRuntime.live_closures(), before_cls)
  assert_eq(@LinuxRuntime.live_gobjects(), before_obj)
}

///|
test "gio: ListStoreOf[T], lazy Iter, InputStream::read_into (zero-copy FixedArray), 0 leaks" {
  let before_obj = @LinuxRuntime.live_gobjects()
  let before_cls = @LinuxRuntime.live_closures()

  fn scope() -> Unit raise {
    // 1. Typed ListStoreOf[SimpleAction]
    let store : @Gio.ListStoreOf[@Gio.SimpleAction] = @Gio.ListStoreOf::new()
    store.append(@Gio.SimpleAction::new("alpha"))
    store.append(@Gio.SimpleAction::new("beta"))
    store.append(@Gio.SimpleAction::new("gamma"))
    assert_eq(store.length(), 3)
    assert_true(!store.is_empty())
    assert_eq(store[0].unwrap().name(), "alpha")
    assert_true(store[9] is None)
    let first_name = store.iter().take(1).map(fn(a) { a.name() }).collect()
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
  assert_eq(@LinuxRuntime.live_closures(), before_cls)
  assert_eq(@LinuxRuntime.live_gobjects(), before_obj)
}

///|
test "gio: custom SubclassBuilder implementing GListModel + lazy iter + items-changed" {
  let before_obj = @LinuxRuntime.live_gobjects()
  let backing : Map[UInt64, Array[String]] = Map([])

  let gtype = @LinuxRuntime.SubclassBuilder::new(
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
              Some(@LinuxRuntime.IsGObject::as_gobject(@Gio.SimpleAction::new(xs[i])))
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

  let before_cls = @LinuxRuntime.live_closures()

  fn scope() -> Unit raise {
    let raw = @LinuxRuntime.new_object(gtype).unwrap()
    backing.set(raw.addr(), ["act-0", "act-1", "act-2"])
    let model : @Gio.ListModel = @LinuxRuntime.cast(raw).unwrap()
    assert_eq(model.length(), 3)

    let changed : Ref[(UInt, UInt, UInt)] = { val: (0U, 0U, 0U) }
    let sid = model.connect_items_changed(fn(_m, pos, rm, add) {
      changed.val = (pos, rm, add)
    })

    let names = model.iter().take(2).map(fn(o) {
      let a : @Gio.SimpleAction = @LinuxRuntime.cast(o).unwrap()
      a.name()
    }).collect()
    assert_eq(names, ["act-0", "act-1"])

    backing.get(raw.addr()).unwrap().push("act-3")
    @LinuxRuntime.list_model_items_changed(model, 3U, 0U, 1U)
    assert_eq(changed.val, (3U, 0U, 1U))
    assert_eq(model.length(), 4)
    @LinuxRuntime.disconnect(model, sid)
  }

  scope()
  assert_eq(@LinuxRuntime.live_closures(), before_cls)
  assert_eq(@LinuxRuntime.live_gobjects(), before_obj)
}

///|
test "gio async: with_timeout_ms auto-cancels InputStream::read_bytes_async via implicit GCancellable" {
  let before_obj = @LinuxRuntime.live_gobjects()
  let before_cls = @LinuxRuntime.live_closures()
  let timed_out : Ref[Bool] = { val: false }

  @LinuxRuntime.run_async_with_glib(async fn() {
    let listener = @Gio.SocketListener::new()
    let port = listener.add_any_inet_port(None)
    let client = @Gio.SocketClient::new()
    let conn = client.connect_to_host_async("127.0.0.1", port)
    let stream = conn.input_stream()
    let res = @LinuxRuntime.with_timeout_ms(30, async fn() {
      ignore(stream.read_bytes_async(64UL))
      true
    })
    timed_out.val = res is None
    ignore(conn.close())
    listener.close()
    @LinuxRuntime.sleep_ms(15)
  })

  assert_true(timed_out.val)
  @LinuxRuntime.pump_glib_events_ms(0)
  assert_eq(@LinuxRuntime.live_closures(), before_cls)
  assert_eq(@LinuxRuntime.live_gobjects(), before_obj)
}

///|
test "gio: T::cast checked downcasts (classes and interfaces)" {
  let action = @Gio.SimpleAction::new("cast-me")
  let obj = action.as_gobject_object()
  assert_true(@Gio.SimpleAction::cast(obj) is Some(_))
  assert_true(@Gio.Action::cast(obj) is Some(_))
  assert_true(@Gio.Menu::cast(obj) is None)
  match @Gio.SimpleAction::cast(obj) {
    Some(a) => assert_eq(a.name(), "cast-me")
    None => fail("cast failed")
  }
}

///|
test "gio: LNX-10 DBusNodeInfo & DBusMethodInvocation export XML introspection" {
  let xml =
    #|<node>
    #|  <interface name="org.opraying.TestEcho">
    #|    <method name="Echo">
    #|      <arg type="s" name="input" direction="in"/>
    #|      <arg type="s" name="output" direction="out"/>
    #|    </method>
    #|  </interface>
    #|</node>
  let node = @Gio.DBusNodeInfo::new_for_xml(xml)
  let iface = node.lookup_interface("org.opraying.TestEcho")
  assert_true(iface is Some(_))
  let m = iface.unwrap().lookup_method("Echo")
  assert_true(m is Some(_))
  let fd_list = @Gio.UnixFDList::new()
  assert_eq(fd_list.length(), 0)
}

///|
test "gio: LNX-11 Settings::on_changed with memory backend" {
  let before_cls = @LinuxRuntime.live_closures()
  fn scope() -> Unit raise {
    match @Gio.SettingsSchemaSource::get_default() {
      Some(src) =>
        match src.lookup("org.gtk.gtk4.Settings.FileChooser", true) {
          Some(schema) => {
            let backend = @Gio.memory_settings_backend_new()
            let settings = @Gio.Settings::new_full(schema, backend~)
            let changed_keys : Array[String] = []
            let sid = settings.on_changed(key="show-hidden", fn(_s, key) {
              changed_keys.push(key)
            })
            assert_true(sid != 0UL)
            let cur = settings.get_boolean("show-hidden")
            assert_true(settings.set_boolean("show-hidden", !cur))
            assert_eq(changed_keys, ["show-hidden"])
            @LinuxRuntime.disconnect(
              settings,
              @LinuxRuntime.SignalHandlerId::from_raw(sid),
            )
          }
          None => ()
        }
      None => ()
    }
  }
  scope()
  assert_eq(@LinuxRuntime.live_closures(), before_cls)
}
