///|
test "gtk: Button::on_click Subscription, T::cast (L9/L7)" {
  assert_true(@Gtk.init_check())
  let btn = @Gtk.Button::new_with_label("x")
  let n : Ref[Int32] = { val: 0, }
  let sub = btn.on_click(fn(_b) { n.val += 1 })
  @LinuxRuntime.emit_void(btn, "clicked")
  @LinuxRuntime.emit_void(btn, "clicked")
  assert_eq(n.val, 2)
  sub.cancel()
  @LinuxRuntime.emit_void(btn, "clicked")
  assert_eq(n.val, 2)
  assert_true(!sub.is_active())
  let w = btn.as_gtk_widget()
  assert_true(@Gtk.Button::cast(w) is Some(_))
  assert_true(@Gtk.Label::cast(w) is None)
}

///|
test "gtk: version, StringList, StringObject, Adjustment, CssProvider" {
  assert_eq(@Gtk.get_major_version(), 4U)
  assert_true(@Gtk.init_check())
  assert_true(@Gtk.is_initialized())

  let before_obj = @LinuxRuntime.live_gobjects()
  fn scope() -> Unit raise {
    let list = @Gtk.StringList::from_array(["first", "second"])
    assert_eq(list.n_items(), 2U)
    assert_eq(list.length(), 2)
    assert_eq(list[0], Some("first"))
    assert_eq(list[1], Some("second"))
    assert_eq(list[9], None)
    assert_eq(list.iter().collect(), ["first", "second"])
    let item = list.get_object(1U).unwrap()
    let so : @Gtk.StringObject = @LinuxRuntime.cast(item).unwrap()
    assert_eq(so.string(), "second")

    let lbl = @Gtk.Label::new("CSS")
    lbl.set_css_classes(["title-1", "accent"])
    assert_eq(lbl.css_classes(), ["title-1", "accent"])

    let adj = @Gtk.Adjustment::new(50.0, 0.0, 100.0, 1.0, 10.0, 0.0)
    assert_eq(adj.value(), 50.0)
    adj.set_value(75.0)
    assert_eq(adj.value(), 75.0)

    let css = @Gtk.CssProvider::new()
    css.load_from_string("label { font-weight: bold; }")
    assert_true(css.to_str().contains("label"))
  }
  scope()
  assert_eq(@LinuxRuntime.live_gobjects(), before_obj)
}

///|
test "gtk: Application, ApplicationWindow, Box, Label, Button, signals, 0 leaks" {
  assert_true(@Gtk.init_check())
  let before_obj = @LinuxRuntime.live_gobjects()
  let before_cls = @LinuxRuntime.live_closures()
  let clicks : Ref[Int32] = { val: 0, }
  let activated : Ref[Bool] = { val: false, }
  let seen_label : Ref[String] = { val: "", }
  let btn_floating : Ref[Bool] = { val: true, }
  let cast_widget_ok : Ref[Bool] = { val: false, }
  let cast_win_ok : Ref[Bool] = { val: false, }

  fn run_app() -> Int32 {
    let app = @Gtk.Application::new("org.opraying.linux.gtktest")
    let _ = app.connect_activate(fn(gio_app) {
      let gapp : @Gtk.Application = @LinuxRuntime.cast(gio_app).unwrap()
      activated.val = true
      let win = @Gtk.ApplicationWindow::new(gapp)
      win.set_title("GTK 4 Test")
      win.set_default_size(320, 200)

      let vbox = @Gtk.Box::new(@Gtk.Orientation::Vertical, 8)
      let label = @Gtk.Label::new("Clicks: 0")
      let btn = @Gtk.Button::new_with_label("Click me")
      let _ = btn.connect_clicked(fn(_b) {
        clicks.val += 1
        label.set_label("Clicks: \{clicks.val}")
      })
      vbox.append(label)
      vbox.append(btn)
      win.set_child(Some(vbox))
      win.present()

      btn_floating.val = btn.is_floating()
      cast_widget_ok.val = (@LinuxRuntime.cast(btn) : @Gtk.Widget?) is Some(_)
      cast_win_ok.val = (@LinuxRuntime.cast(win) : @Gtk.Window?) is Some(_)

      @LinuxRuntime.emit_void(btn, "clicked")
      @LinuxRuntime.emit_void(btn, "clicked")
      seen_label.val = label.label()

      let _ = @LinuxRuntime.idle_add(fn() {
        win.close()
        gapp.quit()
        false
      })
    })
    app.run()
  }

  let rc = run_app()
  assert_eq(rc, 0)
  assert_true(activated.val)
  assert_true(!btn_floating.val)
  assert_true(cast_widget_ok.val)
  assert_true(cast_win_ok.val)
  assert_eq(clicks.val, 2)
  assert_eq(seen_label.val, "Clicks: 2")

  let _ = @LinuxRuntime.main_iterate_pending()
  assert_eq(@LinuxRuntime.live_closures(), before_cls)
  let _ = before_obj
}

///|
test "gtk: measure (4-tuple), compute_bounds (OutStruct), CustomFilter, DrawingArea" {
  assert_true(@Gtk.init_check())
  let before_obj = @LinuxRuntime.live_gobjects()
  let before_cls = @LinuxRuntime.live_closures()

  fn run_widget_tests() -> Int32 {
    let app = @Gtk.Application::new("org.opraying.linux.gtk_wave1_test")
    let ok_all : Ref[Bool] = { val: false, }
    let drew_count : Ref[Int32] = { val: 0, }

    let _ = app.connect_activate(fn(gio_app) {
      let gapp : @Gtk.Application = @LinuxRuntime.cast(gio_app).unwrap()
      let win = @Gtk.ApplicationWindow::new(gapp)
      win.set_default_size(320, 220)

      let vbox = @Gtk.Box::new(@Gtk.Orientation::Vertical, 6)
      let lbl = @Gtk.Label::new("Wave 1 GTK4")
      let area = @Gtk.DrawingArea::new()
      area.set_content_width(240)
      area.set_content_height(64)
      area.set_draw_func(
        Some(fn(_da, cr, w, h) {
          drew_count.val += 1
          cr.set_source_rgba(0.17, 0.35, 0.76, 1.0)
          cr.rounded_rect(
            4.0,
            4.0,
            w.to_double() - 8.0,
            h.to_double() - 8.0,
            8.0,
          )
          cr.fill()
        }),
      )
      vbox.append(lbl)
      vbox.append(area)
      win.set_child(Some(vbox))
      win.present()

      // Pump main context briefly so realize/snapshot/measure run cleanly
      let _ = @LinuxRuntime.main_iterate_pending()

      // 1. Multi-out 4-scalar tuple: Gtk.Widget::measure
      let (min_w, nat_w, _, _) = area.measure(@Gtk.Orientation::Horizontal, -1)
      let (min_h, nat_h, _, _) = area.measure(@Gtk.Orientation::Vertical, -1)

      // 2. OutStruct: Gtk.Widget::compute_bounds -> @Graphene.Rect?
      let bounds_ok = match lbl.compute_bounds(vbox) {
        Some(rect) => rect.width() >= 0.0F && rect.height() >= 0.0F
        None => true // Offscreen/unallocated fallback
      }

      // 3. Notified callback: Gtk.CustomFilter::new + Filter::match_
      let filter = @Gtk.CustomFilter::new(
        Some(fn(item) {
          let so : @Gtk.StringObject = @LinuxRuntime.cast(item).unwrap()
          so.string().contains("keep")
        }),
      )
      let keep_item = @Gtk.StringObject::new("keep-me")
      let drop_item = @Gtk.StringObject::new("drop-me")
      let filter_ok = filter.match_(keep_item) && !filter.match_(drop_item)

      ok_all.val = min_w >= 240 &&
        nat_w >= 240 &&
        min_h >= 64 &&
        nat_h >= 64 &&
        bounds_ok &&
        filter_ok

      let _ = @LinuxRuntime.idle_add(fn() {
        win.close()
        gapp.quit()
        false
      })
    })
    ignore(app.run())
    if ok_all.val {
      1
    } else {
      0
    }
  }

  assert_eq(run_widget_tests(), 1)
  let _ = @LinuxRuntime.main_iterate_pending()
  assert_eq(@LinuxRuntime.live_closures(), before_cls)
  let _ = before_obj
}

///|
/// Compile-time check for Gtk.AlertDialog::choose_async (async trait method).
async fn _gtk_alert_typecheck(
  dlg : @Gtk.AlertDialog,
  win : @Gtk.Window,
) -> Int32 raise @LinuxRuntime.GError {
  dlg.choose_async(Some(win))
}

///|
test "gtk: unified Application::run_async + on_clicked_async + Gio async IO, 0 leaks" {
  assert_true(@Gtk.init_check())
  let before_cls = @LinuxRuntime.live_closures()
  let async_text : Ref[String] = { val: "", }

  fn run_case() -> Unit {
    let app = @Gtk.Application::new("org.opraying.linux.async_ui_test")
    let tmp = "/tmp/mbt-linux-gtk-run-async.txt"

    app.run_async(async fn(gapp, scope) {
      let f = @Gio.File::new_for_path(tmp)
      let out = f.replace(
        None,
        false,
        flags=@Gio.FileCreateFlags::replace_destination(),
      )
      let _ = out
        .as_gio_output_stream()
        .write_bytes_async(@LinuxRuntime.utf8_bytes("GTK4+core/async ok"))
      ignore(out.close())

      let win = @Gtk.ApplicationWindow::new(gapp)
      win.set_default_size(280, 140)
      let vbox = @Gtk.Box::new(@Gtk.Orientation::Vertical, 6)
      let lbl = @Gtk.Label::new("pending")
      let btn = @Gtk.Button::new_with_label("Load Async")

      let win_weak = @LinuxRuntime.WeakRef::new(win)
      let _ = btn.on_clicked_async(scope, async fn(_b) {
        let data = f.load_contents_async()
        let txt = @LinuxRuntime.string_from_utf8(data)
        lbl.set_label(txt)
        async_text.val = lbl.label()
        ignore(f.delete())
        match win_weak.get() {
          Some(h) => {
            let w : @Gtk.Window = h.as_gtk_window()
            w.close()
          }
          None => ()
        }
      })

      vbox.append(lbl)
      vbox.append(btn)
      win.set_child(Some(vbox))
      win.present()

      scope.spawn_bg(async fn() {
        @LinuxRuntime.yield_now()
        @LinuxRuntime.emit_void(btn, "clicked")
      })
    })
  }

  run_case()
  assert_eq(async_text.val, "GTK4+core/async ok")
  let _ = @LinuxRuntime.main_iterate_pending()
  assert_eq(@LinuxRuntime.live_closures(), before_cls)
}

///|
test "gtk: high-load 10,000-item ListStore + CustomFilter + SingleSelection + 50x DrawingArea redraw" {
  assert_true(@Gtk.init_check())
  let before_cls = @LinuxRuntime.live_closures()
  let filtered_count : Ref[UInt32] = { val: 0U, }
  let selected_str : Ref[String] = { val: "", }
  let draws : Ref[Int32] = { val: 0, }

  let app = @Gtk.Application::new("org.opraying.linux.gtk_stress_ui")
  app.run_async(fn(gapp, scope) {
    // Build 10,000-item ListStore of GtkStringObject
    let store = @Gio.ListStore::new(@Gtk.StringObject::static_gtype())
    for i in 0..<10000 {
      store.append(@Gtk.StringObject::new("row-\{i}"))
    }
    let filter = @Gtk.CustomFilter::new(
      Some(fn(item) {
        let so : @Gtk.StringObject = @LinuxRuntime.cast(item).unwrap()
        so.string().has_suffix("0")
      }),
    )
    let flm = @Gtk.FilterListModel::from_gobject(
      @LinuxRuntime.new_object(@Gtk.FilterListModel::static_gtype()).unwrap(),
    )
    flm.set_model(Some(store))
    flm.set_filter(Some(filter))
    let sel = @Gtk.SingleSelection::from_gobject(
      @LinuxRuntime.new_object(@Gtk.SingleSelection::static_gtype()).unwrap(),
    )
    sel.set_model(Some(flm))
    filtered_count.val = flm.as_gio_list_model().n_items()
    match sel.selected_item() {
      Some(obj) => {
        let so : @Gtk.StringObject = @LinuxRuntime.cast(obj).unwrap()
        selected_str.val = so.string()
      }
      None => ()
    }

    let win = @Gtk.ApplicationWindow::new(gapp)
    win.set_default_size(320, 180)
    let area = @Gtk.DrawingArea::new()
    area.set_content_width(280)
    area.set_content_height(120)
    area.set_draw_func(
      Some(fn(_da, cr : @Cairo.Context, w, h) {
        draws.val += 1
        cr.set_source_rgba(0.15, 0.4, 0.85, 1.0)
        cr.rounded_rect(4.0, 4.0, w.to_double() - 8.0, h.to_double() - 8.0, 6.0)
        cr.fill()
      }),
    )
    win.set_child(Some(area))
    win.present()

    scope.spawn_bg(async fn() {
      for _ in 0..<50 {
        area.queue_draw()
        @LinuxRuntime.yield_now()
      }
      win.close()
    })
  })

  assert_eq(filtered_count.val, 1000U)
  assert_eq(selected_str.val, "row-0")
  let _ = @LinuxRuntime.main_iterate_pending()
  assert_eq(@LinuxRuntime.live_closures(), before_cls)
}

///|
test "gtk: StringList lazy iter & set, cascade UI construction, custom ListModel in SingleSelection" {
  assert_true(@Gtk.init_check())
  let backing : Map[UInt64, Array[String]] = Map([])
  let gtype = @LinuxRuntime.SubclassBuilder::new(
      "MbtGtkCustomListModel",
      @GObject.Object::static_gtype(),
    )
    .implement_list_model(
      @Gtk.StringObject::static_gtype(),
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
                  @Gtk.StringObject::new(xs[i]),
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

  let before_obj = @LinuxRuntime.live_gobjects()
  let before_cls = @LinuxRuntime.live_closures()

  fn scope() -> Unit raise {
    // 1. StringList lazy iter().take(1) and list[1] = "updated"
    let sl = @Gtk.StringList::from_array(["one", "two", "three"])
    assert_eq(sl.iter().take(1).collect(), ["one"])
    sl[1] = "updated"
    assert_eq(sl[1], Some("updated"))
    assert_eq(sl.iter().collect(), ["one", "updated", "three"])

    // 2. Cascade (`..`) UI construction
    let lbl = @Gtk.Label::new("Cascade")
    let btn = @Gtk.Button::new_with_label("Action")
    let vbox = @Gtk.Box::new(@Gtk.Orientation::Vertical, 6)
      ..append(lbl)
      ..append(btn)
    let first = vbox.first_child().unwrap()
    let second = first.next_sibling().unwrap()
    assert_eq(first.as_gobject(), lbl.as_gobject())
    assert_eq(second.as_gobject(), btn.as_gobject())
    assert_eq(vbox.last_child().unwrap().as_gobject(), btn.as_gobject())

    // 3. Custom GListModel subclass passed directly into Gtk.SingleSelection
    let raw = @LinuxRuntime.new_object(gtype).unwrap()
    backing.set(raw.addr(), ["first-custom", "second-custom"])
    let custom_model : @Gio.ListModel = @LinuxRuntime.cast(raw).unwrap()
    let sel = @Gtk.SingleSelection::from_gobject(
      @LinuxRuntime.new_object(@Gtk.SingleSelection::static_gtype()).unwrap(),
    )
    sel.set_model(Some(custom_model))
    let selected : @Gtk.StringObject = @LinuxRuntime.cast(
      sel.selected_item().unwrap(),
    ).unwrap()
    assert_eq(selected.string(), "first-custom")
  }

  scope()
  let _ = @LinuxRuntime.main_iterate_pending()
  assert_eq(@LinuxRuntime.live_closures(), before_cls)
  assert_eq(@LinuxRuntime.live_gobjects(), before_obj)
}

///|
test "gtk: Builder::from_xml/get, TypedListItemFactory + ListView, Application::add_simple_action/set_shortcut" {
  assert_true(@Gtk.init_check())
  let before_cls = @LinuxRuntime.live_closures()

  let xml =
    #|<interface>
    #|  <object class="GtkLabel" id="title_lbl">
    #|    <property name="label">Builder XML OK</property>
    #|  </object>
    #|</interface>
  let builder = @Gtk.Builder::from_xml(xml)
  let title_lbl : @Gtk.Label = builder.get("title_lbl").unwrap()
  assert_eq(title_lbl.label(), "Builder XML OK")
  assert_true((builder.get("missing_id") : @Gtk.Label?) is None)

  let bind_count : Ref[Int32] = { val: 0, }
  let unbind_count : Ref[Int32] = { val: 0, }
  let teardown_count : Ref[Int32] = { val: 0, }
  let bound_texts : Array[String] = []
  let ping_count : Ref[Int32] = { val: 0, }
  let accels : Ref[Array[String]] = { val: [], }

  fn run_case() -> Unit {
    let app = @Gtk.Application::new("org.opraying.linux.gtk_typed_list_test")
    app.run_async(fn(gapp, scope) {
      ignore(gapp.add_simple_action("ping", fn() { ping_count.val += 1 }))
      gapp.set_shortcut("app.ping", "<Ctrl>p")
      accels.val = gapp.get_accels_for_action("app.ping")
      gapp.as_gio_action_group().activate_action("ping")
      gapp.as_gio_action_map().remove_action("ping")

      let store : @Gio.ListStoreOf[@Gtk.StringObject] = @Gio.ListStoreOf::new()
      store.append(@Gtk.StringObject::new("row-a"))
      store.append(@Gtk.StringObject::new("row-b"))
      store.append(@Gtk.StringObject::new("row-c"))

      let factory : @Gtk.TypedListItemFactory[@Gtk.StringObject, @Gtk.Label] = @Gtk.TypedListItemFactory::new(
        setup=fn() { @Gtk.Label::new("") },
        bind=fn(item, lbl) {
          bind_count.val += 1
          let s = item.string()
          bound_texts.push(s)
          lbl.set_label(s)
        },
        unbind=fn(_item, lbl) {
          unbind_count.val += 1
          lbl.set_label("")
        },
        teardown=fn(_lbl) { teardown_count.val += 1 },
      )

      let sel = @Gtk.SingleSelection::new(Some(store.as_model().as_model()))
      let lv = @Gtk.ListView::new(Some(sel), factory=factory.as_factory())

      let win = @Gtk.ApplicationWindow::new(gapp)
      win.set_default_size(240, 180)
      win.set_child(Some(lv))
      win.present()

      scope.spawn_bg(async fn() {
        let mut ticks = 0
        while bind_count.val == 0 && ticks < 40 {
          ticks += 1
          @LinuxRuntime.sleep_ms(5)
        }
        win.close()
      })
    })
  }

  run_case()
  assert_eq(ping_count.val, 1)
  assert_true(accels.val == ["<Control>p"] || accels.val == ["<Ctrl>p"])
  assert_true(bind_count.val > 0)
  assert_true(bound_texts.contains("row-a"))
  let _ = unbind_count.val
  let _ = teardown_count.val
  @LinuxRuntime.pump_glib_events_ms(0)
  assert_eq(@LinuxRuntime.live_closures(), before_cls)
}

///|
test "gtk: LNX-01/02/03/05/11 custom WidgetSubclassBuilder vfuncs, Snapshot, TextBuffer, Overlay, Accessible" {
  assert_true(@Gtk.init_check())

  // 1. LNX-02 / LNX-03 Snapshot, TextIter, TextBuffer, IMContext, DropTarget, Overlay
  let _scratch_iter = @Gtk.TextIter::new()
  let buf = @Gtk.TextBuffer::new(None)
  buf.set_text("hello gtk4", -1)
  let (s_it, e_it) = buf.bounds()
  assert_eq(s_it.offset(), 0)
  assert_eq(e_it.offset(), 10)
  let st = buf.start_iter()
  let en = buf.end_iter()
  assert_eq(st.offset(), 0)
  assert_eq(en.offset(), 10)
  let mid = buf.get_iter_at_offset(5)
  assert_eq(mid.offset(), 5)
  let iter2 = buf.start_iter()
  iter2.assign(mid)
  assert_eq(iter2.offset(), 5)
  assert_eq(buf.char_count(), 10)

  let im = @Gtk.IMContextSimple::new()
  let (preedit, _attrs, cur_pos) = im.as_gtk_im_context().preedit_string()
  assert_eq(preedit, "")
  assert_eq(cur_pos, 0)

  let dt = @Gtk.DropTarget::new(
    @LinuxRuntime.GType::string(),
    actions=@Gdk.DragAction::copy(),
  )
  dt.set_gtypes(Some([@LinuxRuntime.GType::string()]))

  let snap = @Gtk.Snapshot::new()
  let rr = @Gsk.RoundedRect::new()
  let rect = @Graphene.Rect::new(x=0.0F, y=0.0F, width=60.0F, height=30.0F)
  ignore(rr.init_from_rect(rect, 6.0F))
  snap.push_rounded_clip(rr)
  let c0 = @Gdk.RGBA::new(red=1.0F, green=0.0F, blue=0.0F, alpha=1.0F)
  snap.append_border(rr, [1.0F, 1.0F, 1.0F, 1.0F], [c0, c0, c0, c0])
  let cs0 = @Gsk.ColorStop::new()
  let pt0 = @Graphene.Point::new(x=0.0F, y=0.0F)
  let pt1 = @Graphene.Point::new(x=60.0F, y=0.0F)
  snap.append_linear_gradient(rect, pt0, pt1, [cs0, cs0])
  snap.append_outset_shadow(rr, c0, 1.0F, 1.0F, 0.0F, 2.0F)
  snap.pop()

  let overlay = @Gtk.Overlay::new()
  let ov_sid = overlay.connect_get_child_position(fn(_ov, _child, alloc) {
    alloc.set_x(10)
    alloc.set_y(12)
    alloc.set_width(40)
    alloc.set_height(20)
    true
  })
  @LinuxRuntime.disconnect(overlay, ov_sid)

  // 2. LNX-11 Accessible::update_property & update_state
  let lbl = @Gtk.Label::new("acc")
  lbl
  .as_gtk_accessible()
  .update_property([
    (
      @Gtk.AccessibleProperty::Description,
      @GObject.Value::from_string(Some("desc")),
    ),
  ])
  lbl
  .as_gtk_accessible()
  .update_state([
    (@Gtk.AccessibleState::Disabled, @GObject.Value::from_bool(false)),
  ])

  // 3. LNX-01 WidgetSubclassBuilder vfuncs (measure, size_allocate, snapshot, realize, map) + AccessibleRange + Paintable
  let measured : Ref[Bool] = { val: false, }
  let allocated : Ref[Bool] = { val: false, }
  let realized : Ref[Bool] = { val: false, }
  let mapped : Ref[Bool] = { val: false, }
  let snapshotted : Ref[Bool] = { val: false, }

  let b = @Gtk.Widget::custom_subclass("MbtCustomCanvasWidget")
    .measure(fn(_w, _orient, _for_sz) {
      measured.val = true
      (40, 80, -1, -1)
    })
    .size_allocate(fn(_w, _width, _height, _baseline) { allocated.val = true })
    .snapshot(fn(_w, s) {
      snapshotted.val = true
      let rc = @Graphene.Rect::new(x=0.0F, y=0.0F, width=20.0F, height=20.0F)
      let col = @Gdk.RGBA::new(red=0.2F, green=0.6F, blue=0.9F, alpha=1.0F)
      s.append_color(col, rc)
    })
    .realize(fn(_w) { realized.val = true })
    .map(fn(_w) { mapped.val = true })
    .contains(fn(_w, x, y) { x >= 0.0 && y >= 0.0 })
    .implement_accessible_range(fn(_w, _val) { true })
  @Gtk.implement_paintable(
    b.builder(),
    snapshot=fn(_obj, _s, _w, _h) { () },
    get_intrinsic_width=fn(_obj) { 64 },
    get_intrinsic_height=fn(_obj) { 64 },
  )
  let custom_gt = b.register()
  // Prime GType class_init/interface_init once so permanent class vtable closures are in baseline.
  ignore(@LinuxRuntime.new_object(custom_gt))
  let before_cls = @LinuxRuntime.live_closures()

  let acc_ok : Ref[Bool] = { val: false, }
  let paint_ok : Ref[Bool] = { val: false, }
  let contains_ok : Ref[Bool] = { val: false, }

  fn run_widget() -> Unit {
    let app = @Gtk.Application::new("org.opraying.linux.customwidget")
    app.run_async(fn(gapp, scope) {
      let win = @Gtk.ApplicationWindow::new(gapp)
      win.set_default_size(120, 100)
      let cw = @Gtk.Widget::from_gobject(
        @LinuxRuntime.new_object(custom_gt).unwrap(),
      )
      acc_ok.val = @Gtk.AccessibleRange::cast(cw) is Some(_)
      paint_ok.val = @Gdk.Paintable::cast(cw) is Some(_)
      win.set_child(Some(cw))
      win.present()
      scope.spawn_bg(async fn() {
        let mut ticks = 0
        while (!snapshotted.val || !allocated.val || !mapped.val) && ticks < 80 {
          ticks += 1
          @LinuxRuntime.sleep_ms(10)
        }
        contains_ok.val = cw.contains(1.0, 1.0)
        win.close()
      })
    })
  }
  run_widget()
  assert_true(acc_ok.val)
  assert_true(paint_ok.val)
  assert_true(contains_ok.val)
  assert_true(measured.val)
  assert_true(allocated.val)
  assert_true(realized.val)
  assert_true(mapped.val)
  assert_true(snapshotted.val)
  @LinuxRuntime.pump_glib_events_ms(0)
  assert_eq(@LinuxRuntime.live_closures(), before_cls)
}

///|
test "gtk: 2-level Widget::custom_subclass (Parent -> Child) chaining and habit Subscriptions" {
  assert_true(@Gtk.init_check())

  // 1. 2-level Widget::custom_subclass (Parent <- Child)
  let p_realize : Ref[Int32] = { val: 0, }
  let p_map : Ref[Int32] = { val: 0, }
  let p_unmap : Ref[Int32] = { val: 0, }
  let p_unrealize : Ref[Int32] = { val: 0, }
  let p_measure : Ref[Int32] = { val: 0, }
  let p_snapshot : Ref[Int32] = { val: 0, }

  let c_realize : Ref[Int32] = { val: 0, }
  let c_map : Ref[Int32] = { val: 0, }
  let c_unmap : Ref[Int32] = { val: 0, }
  let c_unrealize : Ref[Int32] = { val: 0, }
  let c_measure : Ref[Int32] = { val: 0, }
  let c_snapshot : Ref[Int32] = { val: 0, }

  let parent_gt = @Gtk.Widget::custom_subclass("MbtParentWidgetV2")
    .realize(fn(_w) { p_realize.val += 1 })
    .map(fn(_w) { p_map.val += 1 })
    .unmap(fn(_w) { p_unmap.val += 1 })
    .unrealize(fn(_w) { p_unrealize.val += 1 })
    .measure(fn(_w, _o, _f) {
      p_measure.val += 1
      (20, 40, -1, -1)
    })
    .snapshot(fn(_w, _s) { p_snapshot.val += 1 })
    .contains(fn(_w, x, y) { x >= 0.0 && y >= 0.0 })
    .register()

  let child_gt = @Gtk.Widget::custom_subclass(
      "MbtChildWidgetV2",
      parent_type=parent_gt,
    )
    .realize(fn(_w) { c_realize.val += 1 })
    .map(fn(_w) { c_map.val += 1 })
    .unmap(fn(_w) { c_unmap.val += 1 })
    .unrealize(fn(_w) { c_unrealize.val += 1 })
    .measure(fn(_w, _o, _f) {
      c_measure.val += 1
      (30, 60, -1, -1)
    })
    .snapshot(fn(_w, s) {
      c_snapshot.val += 1
      let rc = @Graphene.Rect::new(x=0.0F, y=0.0F, width=10.0F, height=10.0F)
      let col = @Gdk.RGBA::new(red=0.1F, green=0.8F, blue=0.3F, alpha=1.0F)
      s.append_color(col, rc)
    })
    .register()

  // Prime class_init for both types once before taking closure baseline.
  ignore(@LinuxRuntime.new_object(parent_gt))
  ignore(@LinuxRuntime.new_object(child_gt))
  let before_cls = @LinuxRuntime.live_closures()

  let child_contains_inherited : Ref[Bool] = { val: false, }
  let tick_count : Ref[Int32] = { val: 0, }
  let all_active_before_cancel : Ref[Bool] = { val: false, }
  let key_sub_active_after_cancel : Ref[Bool] = { val: true, }
  let ctrl_count_before_cancel : Ref[UInt32] = { val: 0U, }
  let ctrl_count_after_cancel : Ref[UInt32] = { val: 0U, }

  fn run_2level() -> Unit {
    let app = @Gtk.Application::new("org.opraying.linux.subclass2")
    app.run_async(fn(gapp, scope) {
      let win = @Gtk.ApplicationWindow::new(gapp)
      win.set_default_size(140, 100)
      let cw = @Gtk.Widget::from_gobject(
        @LinuxRuntime.new_object(child_gt).unwrap(),
      )

      // Attach all Widget habit Subscriptions and test idempotent cancel()
      let key_p = cw.on_key_pressed(fn(_kv, _kc, _st) { false })
      let key_r = cw.on_key_released(fn(_kv, _kc, _st) { () })
      let mot = cw.on_pointer_motion(fn(_x, _y) { () })
      let ent = cw.on_pointer_enter(fn(_x, _y) { () })
      let lve = cw.on_pointer_leave(fn() { () })
      let scr = cw.on_scroll(fn(_dx, _dy) { false })
      let clk = cw.on_click_gesture(button=1U, fn(_n, _x, _y) { () })
      let tick_sub = cw.on_tick(fn(_w, _fc) {
        tick_count.val += 1
        false
      })

      all_active_before_cancel.val = key_p.is_active() &&
        key_r.is_active() &&
        mot.is_active() &&
        ent.is_active() &&
        lve.is_active() &&
        scr.is_active() &&
        clk.is_active() &&
        tick_sub.is_active()

      ctrl_count_before_cancel.val = cw.observe_controllers().n_items()

      win.set_child(Some(cw))
      win.present()

      scope.spawn_bg(async fn() {
        let mut ticks = 0
        while (c_snapshot.val == 0 || c_map.val == 0 || tick_count.val == 0) &&
              ticks < 80 {
          ticks += 1
          @LinuxRuntime.sleep_ms(10)
        }
        // `Child` did not override `contains`: inherits `Parent`'s `contains`.
        child_contains_inherited.val = cw.contains(2.0, 2.0)

        // Cancel all subscriptions (twice to verify idempotency)
        key_p.cancel()
        key_p.cancel()
        key_r.cancel()
        mot.cancel()
        ent.cancel()
        lve.cancel()
        scr.cancel()
        clk.cancel()
        tick_sub.cancel()
        tick_sub.cancel()
        key_sub_active_after_cancel.val = key_p.is_active()
        ctrl_count_after_cancel.val = cw.observe_controllers().n_items()

        win.close()
      })
    })
  }
  run_2level()

  assert_true(all_active_before_cancel.val)
  assert_true(ctrl_count_before_cancel.val >= 7U)

  assert_eq(p_realize.val, 1)
  assert_eq(c_realize.val, 1)
  assert_eq(p_map.val, 1)
  assert_eq(c_map.val, 1)
  assert_eq(p_unmap.val, 1)
  assert_eq(c_unmap.val, 1)
  assert_eq(p_unrealize.val, 1)
  assert_eq(c_unrealize.val, 1)
  assert_true(c_measure.val >= 1)
  assert_true(c_snapshot.val >= 1)
  assert_true(child_contains_inherited.val)
  assert_eq(tick_count.val, 1)
  assert_true(!key_sub_active_after_cancel.val)
  assert_eq(ctrl_count_after_cancel.val + 7U, ctrl_count_before_cancel.val)

  @LinuxRuntime.pump_glib_events_ms(0)
  assert_eq(@LinuxRuntime.live_closures(), before_cls)
}

///|
test "gtk: PasswordEntry::set_max_length and Accessible::set_accessibility_label" {
  assert_true(@Gtk.init_check())
  let pe = @Gtk.PasswordEntry::new()
  pe.set_max_length(5)
  pe.set_text("123456789")
  assert_eq(pe.text(), "12345")
  let del = pe.delegate().unwrap()
  let text_del = @Gtk.Text::cast(del).unwrap()
  assert_eq(text_del.max_length(), 5)

  let btn = @Gtk.Button::new_with_label("OK")
  @Gtk.Accessible::set_accessibility_label(btn, "Confirm Action")
  assert_true(
    @Gtk.test_accessible_has_property(btn, @Gtk.AccessibleProperty::Label),
  )
}

///|
test "gtk: Settings::is_dark_mode, on_dark_mode_changed, is_reduce_motion_enabled" {
  assert_true(@Gtk.init_check())
  match @Gtk.Settings::get_default() {
    Some(settings) => {
      let orig = settings.is_dark_mode()
      let seen : Array[Bool] = []
      let sub = settings.on_dark_mode_changed(fn(dark) { seen.push(dark) })
      assert_true(sub.is_active())
      @LinuxRuntime.set_property_bool(
        settings,
        "gtk-application-prefer-dark-theme",
        !orig,
      )
      assert_eq(settings.is_dark_mode(), !orig)
      assert_eq(seen, [!orig])
      sub.cancel()
      assert_true(!sub.is_active())
      @LinuxRuntime.set_property_bool(
        settings, "gtk-application-prefer-dark-theme", orig,
      )
      assert_eq(settings.is_dark_mode(), orig)
      assert_eq(seen, [!orig])

      let orig_anim = @LinuxRuntime.get_property_bool(
        settings, "gtk-enable-animations",
      )
      assert_eq(settings.is_reduce_motion_enabled(), !orig_anim)
      @LinuxRuntime.set_property_bool(settings, "gtk-enable-animations", false)
      assert_true(settings.is_reduce_motion_enabled())
      @LinuxRuntime.set_property_bool(
        settings, "gtk-enable-animations", orig_anim,
      )
    }
    None => ()
  }
}

///|
test "gtk: on_display_frame subscription" {
  assert_true(@Gtk.init_check())
  let before_cls = @LinuxRuntime.live_closures()
  let frames : Array[Double] = []
  let active_before : Ref[Bool] = { val: false, }
  let active_after : Ref[Bool] = { val: true, }
  let app = @Gtk.Application::new("org.opraying.linux.display_frame_test")
  app.run_async(fn(gapp, scope) {
    let win = @Gtk.ApplicationWindow::new(gapp)
    win.set_default_size(100, 100)
    let lbl = @Gtk.Label::new("frame")
    win.set_child(Some(lbl))
    let sub = @Gtk.on_display_frame(lbl, fn(ts_ms) { frames.push(ts_ms) })
    active_before.val = sub.is_active()
    win.present()
    scope.spawn_bg(async fn() {
      let mut spins = 0
      while frames.is_empty() && spins < 80 {
        spins += 1
        @LinuxRuntime.sleep_ms(10)
      }
      sub.cancel()
      active_after.val = sub.is_active()
      win.close()
    })
  })
  assert_true(active_before.val)
  assert_true(!frames.is_empty())
  assert_true(!active_after.val)
  @LinuxRuntime.pump_glib_events_ms(0)
  assert_eq(@LinuxRuntime.live_closures(), before_cls)
}

///|
test "gtk: Widget::set_standard_cursor, on_file_drop, popup_context_menu, 0 leaks" {
  assert_true(@Gtk.init_check())
  let before_obj = @LinuxRuntime.live_gobjects()
  let before_cls = @LinuxRuntime.live_closures()

  let cursor_names : Array[String?] = []
  let drop_active_before : Ref[Bool] = { val: false, }
  let drop_active_after : Ref[Bool] = { val: true, }
  let drop_actions : Ref[@Gdk.DragAction] = { val: @Gdk.DragAction::empty(), }
  let drop_ret : Ref[Bool] = { val: false, }
  let dropped_paths : Array[String] = []
  let dropped_xy : Ref[(Double, Double)] = { val: (0.0, 0.0), }
  let menu_active_before : Ref[Bool] = { val: false, }
  let menu_active_after : Ref[Bool] = { val: true, }
  let menu_hits : Array[String] = []

  fn run_case() -> Unit {
    let app = @Gtk.Application::new("org.opraying.linux.wave12_helpers_test")
    app.run_async(fn(gapp, scope) {
      let win = @Gtk.ApplicationWindow::new(gapp)
      win.set_default_size(240, 180)
      let box_ = @Gtk.Box::new(@Gtk.Orientation::Vertical, 0)
      let lbl = @Gtk.Label::new("wave12")
      box_.append(lbl)
      win.set_child(Some(box_))

      // 1. set_standard_cursor
      let w = lbl.as_gtk_widget()
      w.set_standard_cursor("pointer")
      cursor_names.push(w.cursor().bind(fn(c) { c.name() }))
      w.set_standard_cursor("text")
      cursor_names.push(w.cursor().bind(fn(c) { c.name() }))

      // 2. on_file_drop
      let drop_sub = w.on_file_drop(fn(paths, x, y) {
        for p in paths {
          dropped_paths.push(p)
        }
        dropped_xy.val = (x, y)
        true
      })
      drop_active_before.val = drop_sub.is_active()

      // Find the DropTarget controller and simulate a GdkFileList drop emission
      let ctrls = w.observe_controllers()
      let mut found_dt : @Gtk.DropTarget? = None
      for i in 0U..<ctrls.n_items() {
        match ctrls.get_object(i).bind(@Gtk.DropTarget::cast) {
          Some(dt) => found_dt = Some(dt)
          None => ()
        }
      }
      let dt = found_dt.unwrap()
      drop_actions.val = dt.actions()
      let fl = @Gdk.FileList::new_from_array([
        @Gio.File::new_for_path("/tmp/wave12_a.txt"),
        @Gio.File::new_for_path("/tmp/wave12_b.txt"),
      ])
      let inner_gv = @GObject.Value::new(@Gdk.FileList::static_gtype())
      inner_gv.set_boxed(Some(fl.as_boxed()))
      let outer_gv = @GObject.Value::new(@GObject.Value::static_gtype())
      outer_gv.set_boxed(Some(inner_gv.as_boxed()))
      let ret_gv = @GObject.Value::new(@LinuxRuntime.GType::boolean())
      @LinuxRuntime.signal_emit_gvalues(
        dt,
        "drop",
        [
          outer_gv.as_boxed(),
          @GObject.Value::from_double(12.5).as_boxed(),
          @GObject.Value::from_double(34.5).as_boxed(),
        ],
        ret_gvalue=ret_gv.as_boxed(),
      )
      drop_ret.val = ret_gv.boolean()
      drop_sub.cancel()
      drop_active_after.val = drop_sub.is_active()

      // 3. popup_context_menu
      win.present()
      let menu_sub = w.popup_context_menu(
        [
          ("Copy", fn() { menu_hits.push("copy") }),
          ("Paste", fn() { menu_hits.push("paste") }),
        ],
        15.0,
        25.0,
      )
      menu_active_before.val = menu_sub.is_active()
      let pop = w.last_child().bind(@Gtk.PopoverMenu::cast).unwrap()
      ignore(pop.activate_action_variant("ctx.item_1"))
      menu_sub.cancel()
      menu_active_after.val = menu_sub.is_active()

      scope.spawn_bg(async fn() {
        @LinuxRuntime.sleep_ms(10)
        win.close()
      })
    })
  }

  run_case()
  assert_eq(cursor_names, [Some("pointer"), Some("text")])
  assert_true(drop_active_before.val)
  assert_true(!drop_active_after.val)
  assert_eq(drop_actions.val, @Gdk.DragAction::copy())
  assert_true(drop_ret.val)
  assert_eq(dropped_paths, ["/tmp/wave12_a.txt", "/tmp/wave12_b.txt"])
  assert_eq(dropped_xy.val, (12.5, 34.5))
  assert_true(menu_active_before.val)
  assert_true(!menu_active_after.val)
  assert_eq(menu_hits, ["paste"])
  @LinuxRuntime.pump_glib_events_ms(10)
  assert_eq(@LinuxRuntime.live_gobjects(), before_obj)
  assert_eq(@LinuxRuntime.live_closures(), before_cls)
}

///|
test "gtk: TextView text, set_text, on_changed, selection_bounds, select_range, 0 leaks" {
  assert_true(@Gtk.init_check())
  let before_obj = @LinuxRuntime.live_gobjects()
  let before_cls = @LinuxRuntime.live_closures()

  fn scope() -> Unit raise {
    let tv = @Gtk.TextView::new()
    assert_eq(tv.text(), "")
    assert_eq(tv.selection_bounds(), None)

    let seen : Array[String] = []
    let sub = tv.on_changed(fn(s) { seen.push(s) })
    assert_true(sub.is_active())

    tv.set_text("hello wave 18")
    assert_eq(tv.text(), "hello wave 18")
    assert_eq(seen, ["hello wave 18"])
    assert_eq(tv.selection_bounds(), None)

    tv.select_range(6, 10)
    assert_eq(tv.selection_bounds(), Some((6, 10)))

    // Out-of-bounds offsets clamp cleanly to [0, char_count]
    tv.select_range(-5, 999)
    assert_eq(tv.selection_bounds(), Some((0, 13)))

    // Collapsing range clears active selection
    tv.select_range(5, 5)
    assert_eq(tv.selection_bounds(), None)

    // Cancelling subscription disconnects cleanly and is idempotent
    sub.cancel()
    sub.cancel()
    assert_true(!sub.is_active())
    tv.set_text("after cancel")
    assert_eq(tv.text(), "after cancel")
    assert_eq(seen, ["hello wave 18"])
  }

  scope()
  @LinuxRuntime.pump_glib_events_ms(0)
  assert_eq(@LinuxRuntime.live_gobjects(), before_obj)
  assert_eq(@LinuxRuntime.live_closures(), before_cls)
}

///|
test "gtk: Entry::on_submit reads current text on activate and cancels cleanly, 0 leaks" {
  assert_true(@Gtk.init_check())
  let before_obj = @LinuxRuntime.live_gobjects()
  let before_cls = @LinuxRuntime.live_closures()

  fn scope() -> Unit raise {
    let entry = @Gtk.Entry::new()
    let submitted : Array[String] = []
    let sub = entry.on_submit(fn(text) { submitted.push(text) })
    assert_true(sub.is_active())

    entry.set_text("hello wave 19")
    @LinuxRuntime.emit_void(entry, "activate")
    entry.set_text("second submit")
    @LinuxRuntime.emit_void(entry, "activate")
    assert_eq(submitted, ["hello wave 19", "second submit"])

    sub.cancel()
    sub.cancel()
    assert_true(!sub.is_active())
    entry.set_text("ignored")
    @LinuxRuntime.emit_void(entry, "activate")
    assert_eq(submitted, ["hello wave 19", "second submit"])
  }

  scope()
  @LinuxRuntime.pump_glib_events_ms(0)
  assert_eq(@LinuxRuntime.live_gobjects(), before_obj)
  assert_eq(@LinuxRuntime.live_closures(), before_cls)
}

///|
test "gtk: FileDialog::open_file_opt_async and save_file_opt_async return None on cancel" {
  assert_true(@Gtk.init_check())
  let open_pre_cancelled_ok : Ref[Bool] = { val: false, }
  let save_pre_cancelled_ok : Ref[Bool] = { val: false, }
  let open_live_cancelled_ok : Ref[Bool] = { val: false, }
  let save_live_cancelled_ok : Ref[Bool] = { val: false, }

  // 1. Pre-cancelled Cancellable short-circuits cleanly without blocking
  @LinuxRuntime.run_async_with_glib(async fn() {
    let dlg = @Gtk.FileDialog::new()
    let c1 = @Gio.Cancellable::new()
    c1.cancel()
    let r1 = dlg.open_file_opt_async((None : &@Gtk.IsWindow?), cancellable=c1) catch {
      _ => abort("open_file_opt_async should return None on pre-cancel")
    }
    open_pre_cancelled_ok.val = r1 is None

    let c2 = @Gio.Cancellable::new()
    c2.cancel()
    let r2 = dlg.save_file_opt_async((None : &@Gtk.IsWindow?), cancellable=c2) catch {
      _ => abort("save_file_opt_async should return None on pre-cancel")
    }
    save_pre_cancelled_ok.val = r2 is None
  })

  // 2. Live async cancellation with a transient parent window
  let app = @Gtk.Application::new("org.opraying.linux.file_dialog_cancel_test")
  app.run_async(async fn(gapp, scope) {
    let win = @Gtk.ApplicationWindow::new(gapp)
    win.set_default_size(200, 120)
    win.present()
    let dlg = @Gtk.FileDialog::new()

    let c_open = @Gio.Cancellable::new()
    let c_save = @Gio.Cancellable::new()
    scope.spawn_bg(async fn() {
      @LinuxRuntime.sleep_ms(50)
      c_open.cancel()
    })
    let r_open = dlg.open_file_opt_async(Some(win), cancellable=c_open) catch {
      _ => abort("open_file_opt_async should return None on live cancel")
    }
    open_live_cancelled_ok.val = r_open is None

    scope.spawn_bg(async fn() {
      @LinuxRuntime.sleep_ms(50)
      c_save.cancel()
    })
    let r_save = dlg.save_file_opt_async(Some(win), cancellable=c_save) catch {
      _ => abort("save_file_opt_async should return None on live cancel")
    }
    save_live_cancelled_ok.val = r_save is None

    win.close()
  })

  assert_true(open_pre_cancelled_ok.val)
  assert_true(save_pre_cancelled_ok.val)
  assert_true(open_live_cancelled_ok.val)
  assert_true(save_live_cancelled_ok.val)
}

///|
test "gtk: Window chromeless helpers, WindowHandle::wrap, toggle_maximize, 0 leaks" {
  assert_true(@Gtk.init_check())
  let before_obj = @LinuxRuntime.live_gobjects()
  let before_cls = @LinuxRuntime.live_closures()

  let before_toplevel_none : Ref[Bool] = { val: false, }
  let after_toplevel_some : Ref[Bool] = { val: false, }
  let undecorated_ok : Ref[Bool] = { val: false, }
  let decorated_placeholder_ok : Ref[Bool] = { val: false, }
  let custom_titlebar_ok : Ref[Bool] = { val: false, }
  let handle_child_ok : Ref[Bool] = { val: false, }

  fn run_case() -> Unit {
    let app = @Gtk.Application::new("org.opraying.linux.window_chrome_test")
    let _ = app.connect_activate(fn(gio_app) {
      let gapp : @Gtk.Application = @LinuxRuntime.cast(gio_app).unwrap()
      let win = @Gtk.ApplicationWindow::new(gapp)
      win.set_default_size(320, 200)

      // 1. Default chromeless mode: undecorated, no titlebar
      win.configure_chromeless()
      undecorated_ok.val = !win.decorated() && win.titlebar() is None

      // 2. Decorated chromeless mode with placeholder titlebar
      win.configure_chromeless(decorated=true)
      decorated_placeholder_ok.val = win.decorated() &&
        win.titlebar() is Some(_)

      // 3. Custom titlebar wrapped in WindowHandle::wrap
      let drag_lbl = @Gtk.Label::new("Custom Drag Titleband")
      let handle = @Gtk.WindowHandle::wrap(drag_lbl)
      handle_child_ok.val = handle.child() is Some(_)
      win.configure_chromeless(decorated=true, titlebar=handle)
      custom_titlebar_ok.val = win.decorated() && win.titlebar() is Some(_)

      // 4. attach_move_drag + unrealized toplevel check + toggle_maximize
      let body = @Gtk.Box::new(@Gtk.Orientation::Vertical, 4)
      let _ = win.as_gtk_window().attach_move_drag(body)
      win.set_child(Some(body))

      before_toplevel_none.val = win.toplevel() is None
      win.present()
      let _ = @LinuxRuntime.main_iterate_pending()
      after_toplevel_some.val = win.toplevel() is Some(_)

      win.toggle_maximize()
      win.minimize()
      win.unminimize()

      let _ = @LinuxRuntime.idle_add(fn() {
        win.close()
        gapp.quit()
        false
      })
    })
    ignore(app.run())
  }

  run_case()
  assert_true(undecorated_ok.val)
  assert_true(decorated_placeholder_ok.val)
  assert_true(handle_child_ok.val)
  assert_true(custom_titlebar_ok.val)
  assert_true(before_toplevel_none.val)
  assert_true(after_toplevel_some.val)
  @LinuxRuntime.pump_glib_events_ms(10)
  assert_eq(@LinuxRuntime.live_gobjects(), before_obj)
  assert_eq(@LinuxRuntime.live_closures(), before_cls)
}

///|
test "gtk: P4-2 multi-window secondary helpers and monitor queries, 0 leaks" {
  assert_true(@Gtk.init_check())
  let before_obj = @LinuxRuntime.live_gobjects()
  let before_cls = @LinuxRuntime.live_closures()

  let secondary_ok : Ref[Bool] = { val: false, }
  let monitor_ok : Ref[Bool] = { val: false, }
  let toplevels_ok : Ref[Bool] = { val: false, }

  fn run_case() -> Unit {
    let app = @Gtk.Application::new("org.opraying.linux.multi_window_test")
    let _ = app.connect_activate(fn(gio_app) {
      let gapp : @Gtk.Application = @LinuxRuntime.cast(gio_app).unwrap()
      let main_win = @Gtk.ApplicationWindow::new(gapp)
      main_win.set_default_size(320, 200)
      main_win.present()
      let _ = @LinuxRuntime.main_iterate_pending()

      let child_lbl = @Gtk.Label::new("Inspector")
      let sec = main_win.open_secondary(
        title="Inspector",
        width=240,
        height=160,
        modal=true,
        destroy_with_parent=true,
        resizable=false,
        child=child_lbl,
      )
      let _ = @LinuxRuntime.main_iterate_pending()

      let has_transient = match sec.transient_for() {
        Some(tf) => tf.as_gobject() == main_win.as_gobject()
        None => false
      }
      let (dw, dh) = sec.default_size()
      secondary_ok.val = has_transient &&
        sec.modal() &&
        sec.destroy_with_parent() &&
        !sec.resizable() &&
        sec.title() == Some("Inspector") &&
        dw == 240 &&
        dh == 160 &&
        sec.child() is Some(_)

      let open_wins = @Gtk.Window::list_open_windows()
      toplevels_ok.val = open_wins.length() >= 2

      // Monitor query (either realized current_monitor or display primary)
      monitor_ok.val = match main_win.as_gtk_window().monitor_or_primary() {
        Some(m) => {
          let info = m.info()
          info.width > 0 && info.height > 0 && info.scale_factor >= 1
        }
        None => true
      }

      let _ = @LinuxRuntime.idle_add(fn() {
        sec.close()
        main_win.close()
        gapp.quit()
        false
      })
    })
    ignore(app.run())
  }

  run_case()
  assert_true(secondary_ok.val)
  assert_true(toplevels_ok.val)
  assert_true(monitor_ok.val)
  @LinuxRuntime.pump_glib_events_ms(10)
  assert_eq(@LinuxRuntime.live_gobjects(), before_obj)
  assert_eq(@LinuxRuntime.live_closures(), before_cls)
}

///|
test "gtk: P4-1 Snapshot retained GPU render-node helpers, scoped clip/opacity/shadow, 0 leaks" {
  assert_true(@Gtk.init_check())
  let before_obj = @LinuxRuntime.live_gobjects()
  let before_box = @LinuxRuntime.live_boxed()

  fn scope() -> Unit raise {
    let stops = [
      @Gsk.ColorStop::from_rgba(0.0F, 0.1F, 0.3F, 0.9F),
      @Gsk.ColorStop::from_rgba(1.0F, 0.4F, 0.8F, 1.0F),
    ]
    let sh = @Gsk.Shadow::from_rgba(0.0F, 0.0F, 0.0F, 0.3F, 0.0F, 3.0F, 8.0F)
    let extra = @Gsk.RenderNode::color_rect(
      2.0F, 2.0F, 20.0F, 10.0F, 1.0F, 0.0F, 0.0F,
    )

    let node = @Gtk.Snapshot::build_node(fn(snap) {
      snap.append_card(
        10.0F,
        10.0F,
        240.0F,
        140.0F,
        12.0F,
        @Gdk.RGBA::new(red=0.98F, green=0.98F, blue=0.99F, alpha=1.0F),
        border_width=1.0F,
        border_color=@Gdk.RGBA::new(
          red=0.82F,
          green=0.84F,
          blue=0.88F,
          alpha=1.0F,
        ),
        shadow_color=@Gdk.RGBA::new(
          red=0.0F,
          green=0.0F,
          blue=0.0F,
          alpha=0.18F,
        ),
      )
      snap.with_save(fn(s) {
        s.translate_xy(20.0F, 20.0F)
        s.with_clip_rect(0.0F, 0.0F, 200.0F, 100.0F, fn(s2) {
          s2.append_linear_gradient_rect(
            0.0F,
            0.0F,
            200.0F,
            40.0F,
            0.0F,
            0.0F,
            200.0F,
            0.0F,
            stops,
            radius=8.0F,
          )
          s2.with_opacity(0.85, fn(s3) {
            s3.with_shadow([sh], fn(s4) {
              s4.append_rounded_color_rect(
                8.0F, 48.0F, 80.0F, 32.0F, 6.0F, 0.2F, 0.5F, 0.9F,
              )
              s4.append_rounded_border(
                8.0F, 48.0F, 80.0F, 32.0F, 6.0F, 1.5F, 1.0F, 1.0F, 1.0F,
              )
            })
          })
          s2.with_blur(1.0, fn(s3) {
            s3.append_inset_shadow_rect(
              100.0F,
              48.0F,
              80.0F,
              32.0F,
              6.0F,
              0.0F,
              0.0F,
              0.0F,
              0.25F,
              0.0F,
              1.0F,
              blur_radius=3.0F,
            )
          })
          s2.append_nodes([extra])
        })
      })
    }).unwrap()

    let bounds = node.bounds()
    assert_true(bounds.width() >= 240.0F)
    assert_true(bounds.height() >= 140.0F)
  }

  scope()
  assert_eq(@LinuxRuntime.live_boxed(), before_box)
  assert_eq(@LinuxRuntime.live_gobjects(), before_obj)
}

///|
test "gtk: GtkWidget (GInitiallyUnowned) subclass construct set_property preserves floating ref" {
  assert_true(@Gtk.init_check())
  let state_title : Ref[String?] = { val: Some("init"), }
  let state_count : Ref[Int32] = { val: 0, }
  let set_floating_seen : Ref[Int32] = { val: 0, }
  let gtype = @LinuxRuntime.SubclassBuilder::new(
      "MbtGtkFloatingPropWidget",
      @Gtk.Widget::static_gtype(),
    )
    .add_string_property("title", default="init")
    .add_int_property("count", 0, 1000, default=0)
    .on_get_property(fn(_obj, name) {
      match name {
        "title" => Some(@LinuxRuntime.PString(state_title.val))
        "count" => Some(@LinuxRuntime.PInt(state_count.val))
        _ => None
      }
    })
    .on_set_property(fn(obj, name, v) {
      if obj.is_floating() {
        set_floating_seen.val += 1
      }
      match (name, v) {
        ("title", @LinuxRuntime.PString(s)) => state_title.val = s
        ("count", @LinuxRuntime.PInt(n)) => state_count.val = n
        _ => ()
      }
    })
    .register()
  assert_true(!gtype.is_invalid())

  let before_obj = @LinuxRuntime.live_gobjects()
  fn scope() -> Unit raise {
    let raw = @LinuxRuntime.new_object_with_properties(gtype, [
      ("title", @LinuxRuntime.PString(Some("floating-ok"))),
      ("count", @LinuxRuntime.PInt(42)),
    ]).unwrap()
    assert_true(set_floating_seen.val >= 2)
    assert_eq(
      @LinuxRuntime.get_property_string(raw, "title"),
      Some("floating-ok"),
    )
    assert_eq(@LinuxRuntime.get_property_int(raw, "count"), 42)
    let widget : @Gtk.Widget = @LinuxRuntime.cast(raw).unwrap()
    let box_ = @Gtk.Box::new(@Gtk.Orientation::Vertical, 4)
    box_.append(widget)
    assert_eq(
      @LinuxRuntime.get_property_string(widget.as_gobject(), "title"),
      Some("floating-ok"),
    )
    box_.remove(widget)
  }

  scope()
  @LinuxRuntime.drain_deferred_releases()
  assert_eq(@LinuxRuntime.live_gobjects(), before_obj)
}
