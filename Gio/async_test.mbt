///|
test "gio async: File::load_contents_async, read_async, read_bytes_async, GError, Cancellable" {
  let before_obj = @LinuxRuntime.live_gobjects()
  let before_cls = @LinuxRuntime.live_closures()
  let tmp_path = "/tmp/mbt-linux-gio-async-test.txt"
  let payload = "Hello MoonBit Async GTK/Gio! 你好 🚀"
  let ok_content : Ref[String] = { val: "", }
  let stream_content : Ref[String] = { val: "", }
  let missing_err : Ref[Bool] = { val: false, }
  let cancelled_err : Ref[Bool] = { val: false, }

  @LinuxRuntime.run_async(async fn() {
    // Prepare temp file synchronously via File::replace + OutputStream::write(Bytes)
    let f = @Gio.File::new_for_path(tmp_path)
    let out = f.replace(
      None,
      false,
      flags=@Gio.FileCreateFlags::replace_destination(),
    )
    let raw_bytes = @LinuxRuntime.utf8_bytes(payload)
    let written = out.as_gio_output_stream().write(raw_bytes)
    assert_eq(written, raw_bytes.length().to_int64())
    ignore(out.close())

    // Also verify auto-generated OutputStream::write_bytes_async on a second temp path
    let tmp2 = "/tmp/mbt-linux-gio-async-bytes2.txt"
    let f2w = @Gio.File::new_for_path(tmp2)
    let out2 = f2w.replace(
      None,
      false,
      flags=@Gio.FileCreateFlags::replace_destination(),
    )
    let w2 = out2.as_gio_output_stream().write_bytes_async(b"ok")
    assert_eq(w2, 2L)
    ignore(out2.close())
    ignore(f2w.delete())

    // 1. Load contents asynchronously
    let loaded = f.load_contents_async()
    ok_content.val = @LinuxRuntime.string_from_utf8(loaded)

    // 2. Open + read_bytes_async
    let fin = f.read_async()
    let gbytes = fin.as_gio_input_stream().read_bytes_async(1024UL)
    stream_content.val = @LinuxRuntime.string_from_utf8(gbytes)
    ignore(fin.close())
    ignore(f.delete())

    // 3. Error propagation from background Gio thread
    let missing = @Gio.File::new_for_path(
      "/tmp/mbt-linux-definitely-missing-async-999",
    )
    let err : @LinuxRuntime.GError? = try {
      let _ = missing.load_contents_async()
      None
    } catch {
      e => Some(e)
    }
    missing_err.val = err is Some(_)

    // 4. Cancelled GCancellable raises GError::Failed(g-io-error-quark, CANCELLED)
    let cancel = @Gio.Cancellable::new()
    cancel.cancel()
    let f2 = @Gio.File::new_for_path("/tmp/mbt-linux-cancel-check")
    let cerr : @LinuxRuntime.GError? = try {
      let _ = f2.load_contents_async(cancellable=cancel)
      None
    } catch {
      e => Some(e)
    }
    cancelled_err.val = match cerr {
      Some(e) =>
        e.is_cancelled() && !e.is_timeout() && e.domain() == "g-io-error-quark"
      None => false
    }
    // 5. with_timeout raises a GError with is_timeout()
    let terr : @LinuxRuntime.GError? = try {
      @LinuxRuntime.with_timeout(20, async fn() { @LinuxRuntime.sleep_ms(2000) })
      None
    } catch {
      @LinuxRuntime.GError::Failed(..) as e => Some(e)
      _ => None
    }
    assert_true(terr is Some(e) && e.is_timeout())
    // 6. a missing file is not "unavailable"
    match err {
      Some(e) => assert_true(!e.is_unavailable() && !e.is_cancelled())
      None => ()
    }
  })

  assert_eq(ok_content.val, payload)
  assert_eq(stream_content.val, payload)
  assert_true(missing_err.val)
  assert_true(cancelled_err.val)
  @LinuxRuntime.pump_glib_events_ms(0)
  assert_eq(@LinuxRuntime.live_closures(), before_cls)
  assert_eq(@LinuxRuntime.live_gobjects(), before_obj)

  // GList conversion check (Array[AppInfo])
  let _apps : Array[@Gio.AppInfo] = @Gio.AppInfo::get_all()
}

///|
/// Compile-time check for D-Bus async convenience wrappers.
async fn _dbus_typecheck() -> Unit raise @LinuxRuntime.GError {
  let conn = @Gio.bus_get_async(@Gio.BusType::Session)
  let _reply = conn.call_method_async(
    Some("org.freedesktop.DBus"),
    "/org/freedesktop/DBus",
    "org.freedesktop.DBus",
    "ListNames",
  )
}

///|
test "gio async: 64 concurrent bounded file IO pipelines + timeout cancel storm, 0 leaks" {
  let before_obj = @LinuxRuntime.live_gobjects()
  let before_box = @LinuxRuntime.live_boxed()
  let before_cls = @LinuxRuntime.live_closures()
  let verified : Ref[Int32] = { val: 0, }

  @LinuxRuntime.run_async(async fn() {
    let tasks : Array[async () -> Int32] = Array(capacity=64)
    for i in 0..<64 {
      tasks.push(async fn() {
        let path = "/tmp/mbt-linux-gio-conc-\{i}.txt"
        let msg = "concurrent-payload-\{i}-你好"
        let f = @Gio.File::new_for_path(path)
        let out = f.replace(
          None,
          false,
          flags=@Gio.FileCreateFlags::replace_destination(),
        )
        let written = out
          .as_gio_output_stream()
          .write_bytes_async(@LinuxRuntime.utf8_bytes(msg))
        assert_true(written > 0L)
        ignore(out.close())

        let loaded = f.load_contents_async()
        assert_eq(@LinuxRuntime.string_from_utf8(loaded), msg)
        ignore(f.delete())
        1
      })
    }
    let res = @LinuxRuntime.all_async(tasks, max_concurrent=16)
    let mut sum = 0
    for x in res {
      sum += x
    }
    verified.val = sum

    // Timeout cancellation storm
    let timeouts : Array[async () -> Int32] = Array(capacity=16)
    for i in 0..<16 {
      timeouts.push(async fn() {
        let r = @LinuxRuntime.with_timeout_ms(2, async fn() {
          @LinuxRuntime.sleep_ms(50)
          i
        })
        assert_true(r is None)
        1
      })
    }
    let tres = @LinuxRuntime.all_async(timeouts)
    assert_eq(tres.length(), 16)
  })

  assert_eq(verified.val, 64)
  @LinuxRuntime.pump_glib_events_ms(0)
  assert_eq(@LinuxRuntime.live_closures(), before_cls)
  assert_eq(@LinuxRuntime.live_boxed(), before_box)
  assert_eq(@LinuxRuntime.live_gobjects(), before_obj)
}
