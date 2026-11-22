///|
test "notify: init, app name, Notification construction & urgency, uninit, 0 leaks" {
  let before_obj = @LinuxRuntime.live_gobjects()
  let before_cls = @LinuxRuntime.live_closures()

  fn scope() -> Unit raise {
    assert_true(@Notify.init_(app_name="mbt-linux-test"))
    assert_true(@Notify.is_initted())
    assert_eq(@Notify.get_app_name(), "mbt-linux-test")

    let note = @Notify.Notification::new(
      "MoonBit Desktop",
      body="Wave 3A libnotify binding ready",
      icon="dialog-information",
    )
    note.set_urgency(@Notify.Urgency::Normal)
    note.set_timeout(1500)
    assert_true(
      note.update("MoonBit Desktop", body="Updated summary", icon="emblem-ok"),
    )
    @Notify.uninit()
    assert_false(@Notify.is_initted())
  }

  scope()
  assert_eq(@LinuxRuntime.live_gobjects(), before_obj)
  assert_eq(@LinuxRuntime.live_closures(), before_cls)
}
