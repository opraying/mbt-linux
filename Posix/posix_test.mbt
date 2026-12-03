///|
test "posix: file & directory operations roundtrip and error handling" {
  let base = "/tmp/mbt_linux_posix_test"
  let sub = "\{base}/a/b"
  @Posix.mkdir_p(sub)
  assert_true(@Posix.file_exists(sub))
  assert_true(@Posix.is_dir(sub))

  let fpath = "\{sub}/hello.bin"
  let payload : Bytes = b"abcdef012345"
  @Posix.write_file_bytes(fpath, payload[2:8])
  assert_true(@Posix.file_exists(fpath))
  assert_false(@Posix.is_dir(fpath))
  assert_eq(@Posix.read_file_bytes(fpath), b"cdef01")

  let f2 = "\{sub}/empty.bin"
  @Posix.write_file_bytes(f2, b"")
  assert_eq(@Posix.read_file_bytes(f2), b"")

  let entries = @Posix.list_dir(sub)
  assert_eq(entries, ["empty.bin", "hello.bin"])

  @Posix.remove_file(fpath)
  @Posix.remove_file(f2)
  assert_false(@Posix.file_exists(fpath))

  let missing_err : @Posix.PosixError? = try {
    let _ = @Posix.read_file_bytes(fpath)
    None
  } catch {
    e => Some(e)
  }
  assert_true(missing_err is Some(_))
  let msg = missing_err.unwrap().to_string()
  assert_true(msg.contains("PosixError("))
}

///|
test "posix: PtyMaster open, pts_name, idempotent close, post-close errors" {
  let pty = @Posix.PtyMaster::open()
  assert_true(pty.fd() >= 0)
  let name = pty.pts_name()
  assert_true(name.has_prefix("/dev/"))
  assert_true(@Posix.file_exists(name))
  pty.close()
  assert_eq(pty.fd(), -1)
  assert_eq(pty.pts_name(), "")
  // Idempotent close
  pty.close()
  // Post-close operations fail cleanly with PosixError
  let post_err : @Posix.PosixError? = try {
    pty.set_winsize(cols=80, rows=24)
    None
  } catch {
    e => Some(e)
  }
  assert_true(post_err is Some(_))
}

///|
test "posix: SocketFd connection failures raise PosixError cleanly" {
  let unix_err : @Posix.PosixError? = try {
    let _ = @Posix.SocketFd::connect_unix(
      "/tmp/mbt_linux_no_such_socket_99999.sock",
    )
    None
  } catch {
    e => Some(e)
  }
  assert_true(unix_err is Some(_))

  let bad_port : @Posix.PosixError? = try {
    let _ = @Posix.SocketFd::connect_ipv4("127.0.0.1", 0)
    None
  } catch {
    e => Some(e)
  }
  assert_true(bad_port is Some(_))
}

///|
test "posix: read_file_bytes regular-file fast path and non-regular fallback" {
  let base = "/tmp/mbt_linux_posix_fastpath_test"
  @Posix.mkdir_p(base)
  let fpath = "\{base}/large_64k.bin"
  let size = 65536
  let data = Bytes::makei(size, fn(i) { (i % 251).to_byte() })
  @Posix.write_file_bytes(fpath, data[:])
  let got = @Posix.read_file_bytes(fpath)
  assert_eq(got.length(), size)
  assert_eq(got, data)
  @Posix.remove_file(fpath)

  // Non-regular file (/dev/null) exercises the growable-buffer fallback path.
  let devnull = @Posix.read_file_bytes("/dev/null")
  assert_eq(devnull, b"")
}
