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
    let app = @Gio.Application::new(Some("org.opraying.linux.test"), flags)
    assert_eq(app.get_application_id(), Some("org.opraying.linux.test"))
  }

  scope()
  assert_eq(@GtkRuntime.live_closures(), before_cls)
  assert_eq(@GtkRuntime.live_gobjects(), before_obj)
}
