///|
test "adw: version, StyleManager, ToolbarView, Clamp, PreferencesGroup, ActionRow, SwitchRow, ToastOverlay, 0 leaks" {
  @Adw.init_()
  assert_true(@Adw.is_initialized())
  assert_eq(@Adw.get_major_version(), 1U)

  let before_obj = @GtkRuntime.live_gobjects()
  let before_cls = @GtkRuntime.live_closures()

  fn scope() -> Unit raise {
    let style = @Adw.StyleManager::get_default()
    style.set_prefer_dark(true)
    assert_true(style.is_dark())
    style.set_prefer_dark(false)
    assert_false(style.is_dark())

    let title = @Adw.WindowTitle::new("MoonBit Adw", "Libadwaita Test")
    assert_eq(title.get_title(), "MoonBit Adw")
    assert_eq(title.get_subtitle(), "Libadwaita Test")

    let header = @Adw.HeaderBar::new()
    header.set_title_widget(title_widget=title)

    let switch_row = @Adw.SwitchRow::new()
    switch_row.set_title("Dark Mode")
    assert_false(switch_row.get_active())
    switch_row.set_active(true)
    assert_true(switch_row.get_active())

    let action_row = @Adw.ActionRow::new()
    action_row.set_title("Async Engine")
    action_row.set_subtitle("GLibMainLoopDriver + core/async")

    let group = @Adw.PreferencesGroup::new()
    group.set_title("Controls")
    group.add(switch_row)
    group.add(action_row)

    let clamp = @Adw.Clamp::new()
    clamp.set_maximum_size(600)
    clamp.set_child(child=group)

    let view = @Adw.ToolbarView::new()
    view.add_top_bar(header)
    view.set_content(content=clamp)

    let overlay = @Adw.ToastOverlay::new()
    overlay.set_child(child=view)
    let toast = @Adw.Toast::new("Adw toast verified")
    overlay.add_toast(toast)
  }

  scope()
  assert_eq(@GtkRuntime.live_gobjects(), before_obj)
  assert_eq(@GtkRuntime.live_closures(), before_cls)
}

///|
test "adw: Application::run_async + ApplicationWindow + SwitchRow signal, 0 leaks" {
  let before_obj = @GtkRuntime.live_gobjects()
  let before_cls = @GtkRuntime.live_closures()
  let toggled : Ref[Int] = { val: 0 }
  let seen_dark : Ref[Bool] = { val: false }
  fn run_case() -> Unit {
    let app = @Adw.Application::new(None, @Gio.ApplicationFlags::default_flags())

    app.run_async(fn(a, scope) {
      let win = @Adw.ApplicationWindow::new(a)
      let overlay = @Adw.ToastOverlay::new()
      let view = @Adw.ToolbarView::new()
      let switch_row = @Adw.SwitchRow::new()
      switch_row.set_title("Dark")

      let overlay_weak = @GtkRuntime.WeakRef::new(overlay)
      let _ = switch_row.connect_notify(detail="active", fn(obj, _pspec) {
        match (@GtkRuntime.cast(obj) : @Adw.SwitchRow?) {
          Some(sr) => {
            toggled.val += 1
            let active = sr.get_active()
            let style = @Adw.StyleManager::get_default()
            style.set_prefer_dark(active)
            seen_dark.val = style.is_dark()
            match overlay_weak.get() {
              Some(h) => {
                let ov : @Adw.ToastOverlay = @GtkRuntime.GObjectClass::from_gobject(
                  h,
                )
                ov.add_toast(@Adw.Toast::new("Switched"))
              }
              None => ()
            }
          }
          None => ()
        }
      })

      let group = @Adw.PreferencesGroup::new()
      group.add(switch_row)
      view.set_content(content=group)
      overlay.set_child(child=view)
      win.set_content(content=overlay)
      win.present()

      scope.spawn_bg(async fn() {
        @GtkRuntime.yield_now()
        switch_row.set_active(true)
        @GtkRuntime.yield_now()
        @Adw.StyleManager::get_default().set_prefer_dark(false)
        win.close()
      })
    })
  }

  run_case()
  let _ = @GtkRuntime.main_iterate_pending()
  assert_true(toggled.val >= 1)
  assert_true(seen_dark.val)
  assert_eq(@GtkRuntime.live_gobjects(), before_obj)
  assert_eq(@GtkRuntime.live_closures(), before_cls)
}
