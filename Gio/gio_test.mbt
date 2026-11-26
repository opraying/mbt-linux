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
    let changed : Ref[Int32] = { val: 0, }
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
    let typed_names = store
      .as_gio_list_model()
      .iter_as()
      .map(fn(a : @Gio.SimpleAction) { a.name() })
      .collect()
    assert_eq(typed_names, ["one", "two"])
    @LinuxRuntime.disconnect(store, sig_id)

    // SimpleAction activate signal
    let activated : Ref[Int32] = { val: 0, }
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
    assert_true(
      combined.contains(@Gio.ApplicationFlags::handles_command_line()),
    )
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
    let out = f.replace(
      None,
      false,
      flags=@Gio.FileCreateFlags::replace_destination(),
    )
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
              Some(
                @LinuxRuntime.IsGObject::as_gobject(
                  @Gio.SimpleAction::new(xs[i]),
                ),
              )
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

    let changed : Ref[(UInt32, UInt32, UInt32)] = { val: (0U, 0U, 0U), }
    let sid = model.connect_items_changed(fn(_m, pos, rm, add) {
      changed.val = (pos, rm, add)
    })

    let names = model
      .iter()
      .take(2)
      .map(fn(o) {
        let a : @Gio.SimpleAction = @LinuxRuntime.cast(o).unwrap()
        a.name()
      })
      .collect()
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
  let timed_out : Ref[Bool] = { val: false, }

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

///|
test "gio: P2-4 Settings::{subscribe_changed, get_bool, set_bool, get_view, set_variant, bind_prop}" {
  let shown : Map[UInt64, Bool] = Map([])
  let gtype = @LinuxRuntime.SubclassBuilder::new(
      "MbtTestSettingsTarget",
      @GObject.Object::static_gtype(),
    )
    .add_bool_property("show-hidden", default=false)
    .on_get_property(fn(obj, name) {
      if name == "show-hidden" {
        Some(PBool(shown.get(obj.addr()).unwrap_or(false)))
      } else {
        None
      }
    })
    .on_set_property(fn(obj, name, v) {
      match (name, v) {
        ("show-hidden", PBool(b)) => shown[obj.addr()] = b
        _ => ()
      }
    })
    .register()

  @LinuxRuntime.pump_glib_events_ms(5)
  let before_cls = @LinuxRuntime.live_closures()
  let before_box = @LinuxRuntime.live_boxed()
  let before_obj = @LinuxRuntime.live_gobjects()

  fn scope() -> Unit raise {
    match @Gio.SettingsSchemaSource::get_default() {
      Some(src) =>
        match src.lookup("org.gtk.gtk4.Settings.FileChooser", true) {
          Some(schema) => {
            let backend = @Gio.memory_settings_backend_new()
            let settings = @Gio.Settings::new_full(schema, backend~)
            let target = @GObject.Object::from_gobject(
              @LinuxRuntime.new_object(gtype).unwrap(),
            )
            let hits : Array[String] = []
            let sub = settings.subscribe_changed(key="show-hidden", fn(
              _s,
              key,
            ) {
              hits.push(key)
            })
            assert_true(sub.is_active())
            settings.bind_prop("show-hidden", target, "show-hidden")
            assert_true(settings.set_bool("show-hidden", true))
            assert_true(settings.get_bool("show-hidden"))
            assert_eq(
              @LinuxRuntime.get_property_bool(target, "show-hidden"),
              true,
            )
            assert_true(
              settings.get_view("show-hidden") is @GLib.VariantView::Bool(true),
            )
            assert_true(
              settings.get_user_view("show-hidden")
              is Some(@GLib.VariantView::Bool(true)),
            )
            assert_true(settings.set_variant("show-hidden", false))
            assert_false(settings.get_bool("show-hidden"))
            assert_eq(
              @LinuxRuntime.get_property_bool(target, "show-hidden"),
              false,
            )
            assert_true(hits.length() >= 2)
            @Gio.Settings::unbind(target, "show-hidden")
            sub.cancel()
            sub.cancel()
            assert_false(sub.is_active())
          }
          None => ()
        }
      None => ()
    }
  }

  scope()
  @LinuxRuntime.pump_glib_events_ms(5)
  assert_eq(@LinuxRuntime.live_closures(), before_cls)
  assert_eq(@LinuxRuntime.live_boxed(), before_box)
  assert_eq(@LinuxRuntime.live_gobjects(), before_obj)
}

///|
test "gio: P4-2 StatusNotifierItem XML, TrayPixmap RGBA8->ARGB32_BE, dbusmenu layout encoding, 0 leaks" {
  let before_box = @LinuxRuntime.live_boxed()
  fn scope() -> Unit raise {
    // 1. Both D-Bus introspection XMLs parse cleanly via GDBusNodeInfo
    let sni_node = @Gio.DBusNodeInfo::new_for_xml(@Gio.sni_introspection_xml)
    let sni_iface = sni_node
      .lookup_interface("org.kde.StatusNotifierItem")
      .unwrap()
    assert_true(sni_iface.lookup_method("Activate") is Some(_))
    assert_true(sni_iface.lookup_method("ContextMenu") is Some(_))
    assert_true(sni_iface.lookup_property("IconName") is Some(_))
    assert_true(sni_iface.lookup_property("Menu") is Some(_))

    let menu_node = @Gio.DBusNodeInfo::new_for_xml(
      @Gio.dbusmenu_introspection_xml,
    )
    let menu_iface = menu_node
      .lookup_interface("com.canonical.dbusmenu")
      .unwrap()
    assert_true(menu_iface.lookup_method("GetLayout") is Some(_))
    assert_true(menu_iface.lookup_method("Event") is Some(_))
    assert_true(menu_iface.lookup_property("Version") is Some(_))

    // 2. TrayPixmap::from_rgba8 converts [R,G,B,A] -> network-byte-order [A,R,G,B]
    let rgba = Bytes::from_array([b'\x11', b'\x22', b'\x33', b'\xff'])
    let pm = @Gio.TrayPixmap::from_rgba8(1, 1, rgba)
    assert_eq(pm.width, 1)
    assert_eq(pm.height, 1)
    assert_eq(pm.argb32_be[0], b'\xff')
    assert_eq(pm.argb32_be[1], b'\x11')
    assert_eq(pm.argb32_be[2], b'\x22')
    assert_eq(pm.argb32_be[3], b'\x33')
    let pm_v = @Gio.build_sni_pixmap_variant(Some(pm))
    assert_eq(pm_v.type_string(), "a(iiay)")
    assert_eq(pm_v.n_children(), 1UL)

    // 3. dbusmenu layout encoding with standard item, checkbox, separator, submenu
    let items = [
      @Gio.TrayMenuItem::new(1, "Show Window"),
      @Gio.TrayMenuItem::checkbox(2, "Mute", true),
      @Gio.TrayMenuItem::separator(3),
      @Gio.TrayMenuItem::new(4, "More", children=[
        @Gio.TrayMenuItem::new(5, "About"),
      ]),
    ]
    let layout = @Gio.build_dbusmenu_layout_variant(items)
    assert_eq(layout.type_string(), "(ia{sv}av)")
    assert_eq(layout.get_child_value(0UL).as_int32(), Some(0))
    let children_v = layout.get_child_value(2UL)
    assert_eq(children_v.n_children(), 4UL)
  }
  scope()
  assert_eq(@LinuxRuntime.live_boxed(), before_box)
}

///|
test "gio: P4-2 StatusNotifierItem live session D-Bus export & dbusmenu round-trip" {
  if @GLib.getenv("DBUS_SESSION_BUS_ADDRESS") is None {
    return
  }
  let before_obj = @LinuxRuntime.live_gobjects()
  let before_box = @LinuxRuntime.live_boxed()
  let before_cls = @LinuxRuntime.live_closures()

  let activated_xy : Ref[(Int32, Int32)?] = { val: None, }
  let scrolled : Ref[(Int32, String)?] = { val: None, }
  let clicked_id : Ref[Int32] = { val: -1, }
  let got_title : Ref[String] = { val: "", }
  let got_menu_rev : Ref[UInt32] = { val: 0U, }
  let got_menu_children : Ref[Int32] = { val: 0, }
  let watcher_ok : Ref[Bool] = { val: true, }

  let exported_before : Ref[Bool] = { val: false, }
  let exported_after : Ref[Bool] = { val: true, }

  @LinuxRuntime.try_run_async(async fn() raise @LinuxRuntime.GError {
    let conn = @Gio.bus_get_async(@Gio.BusType::Session)
    let unique = conn.unique_name().unwrap()
    let tray = @Gio.StatusNotifierItem::export_on(
      conn,
      id="org.opraying.linux.test_tray",
      title="Test Tray",
      icon_name="application-x-executable",
      menu_items=[
        @Gio.TrayMenuItem::new(10, "Open"),
        @Gio.TrayMenuItem::separator(11),
        @Gio.TrayMenuItem::new(12, "Quit"),
      ],
      on_activate=fn(x, y) { activated_xy.val = Some((x, y)) },
      on_scroll=fn(d, o) { scrolled.val = Some((d, o)) },
      on_menu_click=fn(id) { clicked_id.val = id },
    )
    exported_before.val = tray.is_exported()

    // Update title & menu items (bumps revision 1 -> 2)
    tray.set_title("Updated Tray")
    tray.set_menu_items([
      @Gio.TrayMenuItem::new(10, "Open"),
      @Gio.TrayMenuItem::new(42, "Ping"),
    ])

    // Query StatusNotifierItem Title property over real D-Bus
    let prop_reply = conn.call_method_async(
      Some(unique),
      tray.object_path(),
      "org.freedesktop.DBus.Properties",
      "Get",
      parameters=@GLib.Variant::tuple_of(["org.kde.StatusNotifierItem", "Title"]),
      reply_type=@GLib.VariantType::new("(v)"),
    )
    got_title.val = prop_reply
      .get_child_value(0UL)
      .get_child_value(0UL)
      .as_string()
      .unwrap_or("")

    // Call Activate & Scroll methods over real D-Bus
    ignore(
      conn.call_method_async(
        Some(unique),
        tray.object_path(),
        "org.kde.StatusNotifierItem",
        "Activate",
        parameters=@GLib.Variant::from_tuple([
          @GLib.Variant::new_int32(120),
          @GLib.Variant::new_int32(340),
        ]),
      ),
    )
    ignore(
      conn.call_method_async(
        Some(unique),
        tray.object_path(),
        "org.kde.StatusNotifierItem",
        "Scroll",
        parameters=@GLib.Variant::from_tuple([
          @GLib.Variant::new_int32(3),
          @GLib.Variant::new_string("vertical"),
        ]),
      ),
    )

    // Call com.canonical.dbusmenu GetLayout & Event("clicked") over real D-Bus
    let layout_reply = conn.call_method_async(
      Some(unique),
      tray.menu_path(),
      "com.canonical.dbusmenu",
      "GetLayout",
      parameters=@GLib.Variant::from_tuple([
        @GLib.Variant::new_int32(0),
        @GLib.Variant::new_int32(-1),
        @GLib.Variant::from_strv([]),
      ]),
      reply_type=@GLib.VariantType::new("(u(ia{sv}av))"),
    )
    got_menu_rev.val = layout_reply
      .get_child_value(0UL)
      .as_uint32()
      .unwrap_or(0U)
    got_menu_children.val = layout_reply
      .get_child_value(1UL)
      .get_child_value(2UL)
      .n_children()
      .to_int()

    ignore(
      conn.call_method_async(
        Some(unique),
        tray.menu_path(),
        "com.canonical.dbusmenu",
        "Event",
        parameters=@GLib.Variant::from_tuple([
          @GLib.Variant::new_int32(42),
          @GLib.Variant::new_string("clicked"),
          @GLib.Variant::new_variant(@GLib.Variant::new_string("")),
          @GLib.Variant::new_uint32(0U),
        ]),
      ),
    )

    // Graceful headless fallback when no StatusNotifierWatcher daemon is running
    watcher_ok.val = tray.register_with_watcher_async()

    tray.unregister()
    exported_after.val = tray.is_exported()
  })

  assert_true(exported_before.val)
  assert_true(!exported_after.val)

  assert_eq(got_title.val, "Updated Tray")
  assert_eq(activated_xy.val, Some((120, 340)))
  assert_eq(scrolled.val, Some((3, "vertical")))
  assert_eq(got_menu_rev.val, 2U)
  assert_eq(got_menu_children.val, 2)
  assert_eq(clicked_id.val, 42)
  assert_true(!watcher_ok.val)
  @LinuxRuntime.pump_glib_events_ms(0)
  assert_eq(@LinuxRuntime.live_boxed(), before_box)
  assert_eq(@LinuxRuntime.live_gobjects(), before_obj)
  assert_eq(@LinuxRuntime.live_closures(), before_cls)
}

///|
test "gio async: GioStreamReader & GioStreamWriter (@io.BinaryReader/@io.BinaryWriter) over MemoryInputStream/MemoryOutputStream" {
  let before_obj = @LinuxRuntime.live_gobjects()
  let before_cls = @LinuxRuntime.live_closures()

  @LinuxRuntime.run_async(async fn() {
    // 1. read_until (excluded and included delimiter, plus trailing EOF segment)
    let in1 = @Gio.MemoryInputStream::new_from_bytes(b"alpha\nbeta\ngamma")
    let reader1 = @Gio.GioStreamReader::new(in1)
    assert_eq(reader1.read_until(b"\n"), Some(b"alpha"))
    assert_eq(
      reader1.read_until(b"\n", include_delimiter=true),
      Some(b"beta\n"),
    )
    assert_eq(reader1.read_until(b"\n"), Some(b"gamma"))
    assert_eq(reader1.read_until(b"\n"), None)
    assert_true(in1.close_async())

    // 2. read_all
    let in2 = @Gio.MemoryInputStream::new_from_bytes(b"hello @io.BinaryReader")
    let reader2 = @Gio.GioStreamReader::new(in2)
    assert_eq(reader2.read_all(), b"hello @io.BinaryReader")
    assert_true(in2.close_async())

    // 3. write_reader -> MemoryOutputStream
    let payload = b"piped-via-write-reader-0123456789"
    let in3 = @Gio.MemoryInputStream::new_from_bytes(payload)
    let reader3 = @Gio.GioStreamReader::new(in3)
    let out = @Gio.MemoryOutputStream::new_resizable()
    let writer = @Gio.GioStreamWriter::new(out)
    writer.write_reader(reader3)
    writer.flush_partial_data()
    assert_true(out.close_async())
    assert_eq(out.steal_as_bytes(), payload)
    assert_true(in3.close_async())
  })

  @LinuxRuntime.pump_glib_events_ms(0)
  assert_eq(@LinuxRuntime.live_closures(), before_cls)
  assert_eq(@LinuxRuntime.live_gobjects(), before_obj)
}
