///|
test "giounix: FDMessage, DesktopAppInfo from KeyFile, InputStream/OutputStream" {
  let before_obj = @LinuxRuntime.live_gobjects()
  fn scope() -> Unit raise {
    let msg = @GioUnix.FDMessage::new()
    assert_true(msg.fd_list().length() == 0)

    assert_true(
      @GioUnix.DesktopAppInfo::new("org.opraying.linux.nonexistent.desktop")
      is None,
    )
    let kf = @GLib.KeyFile::new()
    kf.load_from_string(
      "[Desktop Entry]\nType=Application\nName=MoonBit App\nExec=/usr/bin/true\n",
    )
    match @GioUnix.DesktopAppInfo::new_from_keyfile(kf) {
      Some(info) => assert_eq(info.as_gio_app_info().name(), "MoonBit App")
      None => abort("expected DesktopAppInfo from KeyFile")
    }

    let sin = @GioUnix.InputStream::new(0, false)
    assert_true(sin.fd() == 0)
    let sout = @GioUnix.OutputStream::new(1, false)
    assert_true(sout.fd() == 1)
  }
  scope()
  assert_eq(@LinuxRuntime.live_gobjects(), before_obj)
}
