///|
extern "C" fn c_test_listen_ipv4() -> Int32 = "mbt_posix_test_listen_ipv4"

///|
extern "C" fn c_test_sock_port(fd : Int32) -> Int32 = "mbt_posix_test_sock_port"

///|
#borrow(path)
extern "C" fn c_test_listen_unix(path : String) -> Int32 = "mbt_posix_test_listen_unix"

///|
#borrow(reply)
extern "C" fn c_test_serve_once_bg(
  listen_fd : Int32,
  reply : Bytes,
  len : Int32,
) -> Int32 = "mbt_posix_test_serve_once_bg"

///|
extern "C" fn c_test_close_raw(fd : Int32) -> Unit = "mbt_posix_test_close_raw"

///|
#borrow(path)
extern "C" fn c_test_pty_slave_open(path : String) -> Int32 = "mbt_posix_test_pty_slave_open"

///|
#borrow(data)
extern "C" fn c_test_raw_write(fd : Int32, data : Bytes, len : Int32) -> Int32 = "mbt_posix_test_raw_write"

///|
#borrow(buf)
extern "C" fn c_test_raw_read(
  fd : Int32,
  buf : FixedArray[Byte],
  len : Int32,
) -> Int32 = "mbt_posix_test_raw_read"

///|
test "posix-wb: SocketFd TCP IPv4 loopback echo, read_all, read_some, with_ipv4" {
  let lfd = c_test_listen_ipv4()
  assert_true(lfd >= 0)
  let port = c_test_sock_port(lfd)
  assert_true(port > 0)
  assert_eq(c_test_serve_once_bg(lfd, b"", 0), 0)

  let got = SocketFd::with_ipv4("127.0.0.1", port, fn(sock) raise {
    assert_true(sock.fd() >= 0)
    sock.write_all(b"ping-ipv4")
    sock.read_all()
  })
  assert_eq(got, b"ping-ipv4")

  // Second connection exercising read_some with fixed buffer
  let lfd2 = c_test_listen_ipv4()
  let port2 = c_test_sock_port(lfd2)
  assert_eq(c_test_serve_once_bg(lfd2, b"pong!", 5), 0)
  let sock2 = SocketFd::connect_ipv4("127.0.0.1", port2)
  sock2.write_all(b"hi")
  let buf : FixedArray[Byte] = FixedArray::make(16, b'\x00')
  let nr = sock2.read_some(buf, offset=1, max_len=5)
  assert_eq(nr, 5)
  assert_eq(buf[1], b'p')
  assert_eq(buf[5], b'!')
  sock2.close()
  assert_eq(sock2.fd(), -1)
  sock2.close()
}

///|
test "posix-wb: SocketFd Unix domain loopback with_unix & read_all" {
  let sock_path = "/tmp/mbt_linux_posix_wb.sock"
  let lfd = c_test_listen_unix(sock_path)
  assert_true(lfd >= 0)
  assert_eq(c_test_serve_once_bg(lfd, b"unix-ok", 7), 0)

  let got = SocketFd::with_unix(sock_path, fn(sock) raise {
    sock.write_all(b"hello-unix")
    sock.read_all()
  })
  assert_eq(got, b"unix-ok")
  remove_file(sock_path)
}

///|
test "posix-wb: PtyMaster <-> slave roundtrip write/read & set_winsize" {
  let pty = PtyMaster::open()
  let sfd = c_test_pty_slave_open(pty.pts_name())
  assert_true(sfd >= 0)
  defer c_test_close_raw(sfd)

  pty.set_winsize(cols=120, rows=40)

  assert_eq(pty.write(b"abc"), 3)
  let sbuf : FixedArray[Byte] = FixedArray::make(16, b'\x00')
  assert_eq(c_test_raw_read(sfd, sbuf, 3), 3)
  assert_eq(sbuf[0], b'a')
  assert_eq(sbuf[2], b'c')

  let reply : Bytes = b"xyz"
  assert_eq(c_test_raw_write(sfd, reply, 3), 3)
  let mbuf : FixedArray[Byte] = FixedArray::make(16, b'\x00')
  assert_eq(pty.read(mbuf), 3)
  assert_eq(mbuf[0], b'x')
  assert_eq(mbuf[2], b'z')
  pty.close()
}
