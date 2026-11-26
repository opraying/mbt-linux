///|
/// - **Overlay**: c-procedural
///
/// Zero-GTK / zero-GLib POSIX primitives for file I/O, directories,
/// TCP IPv4 / Unix domain sockets, and POSIX pseudo-terminals (`libc` only).

///|
/// POSIX syscall failure with OS `errno` and `strerror(errno)` message.
#derive(Eq, Debug)
pub suberror PosixError {
  PosixError(errno~ : Int32, message~ : String)
}

///|
pub impl Show for PosixError with fn output(self, logger) {
  match self {
    PosixError(errno~, message~) =>
      logger.write_string("PosixError(\{errno}): \{message}")
  }
}

///|
pub extend PosixError with Eq::{equal, not_equal}

///|
pub extend PosixError with Show::{output, to_string}

///|
priv type FdBox

///|
priv type DirBox

///|
extern "C" fn c_last_errno() -> Int32 = "mbt_posix_last_errno"

///|
extern "C" fn c_strerror(err : Int32) -> String = "mbt_posix_strerror"

///|
#borrow(obj)
extern "C" fn c_keep_alive_fd(obj : FdBox) -> Unit = "mbt_posix_keep_alive"

///|
#borrow(obj)
extern "C" fn c_keep_alive_dir(obj : DirBox) -> Unit = "mbt_posix_keep_alive"

///|
#borrow(s)
extern "C" fn c_keep_alive_string(s : String) -> Unit = "mbt_posix_keep_alive"

///|
#borrow(b)
extern "C" fn c_keep_alive_bytes(b : Bytes) -> Unit = "mbt_posix_keep_alive"

///|
#borrow(buf)
extern "C" fn c_keep_alive_fixed_bytes(buf : FixedArray[Byte]) -> Unit = "mbt_posix_keep_alive"

///|
#borrow(box)
extern "C" fn c_fd_get(box : FdBox) -> Int32 = "mbt_posix_fd_get"

///|
#borrow(box)
extern "C" fn c_fd_close(box : FdBox) -> Unit = "mbt_posix_fd_close"

///|
#borrow(path)
extern "C" fn c_read_file_bytes(path : String) -> Bytes = "mbt_posix_read_file_bytes"

///|
#borrow(path, data)
extern "C" fn c_write_file_bytes(
  path : String,
  data : Bytes,
  off : Int32,
  len : Int32,
) -> Int32 = "mbt_posix_write_file_bytes"

///|
#borrow(path)
extern "C" fn c_file_exists(path : String) -> Int32 = "mbt_posix_file_exists"

///|
#borrow(path)
extern "C" fn c_is_dir(path : String) -> Int32 = "mbt_posix_is_dir"

///|
#borrow(path)
extern "C" fn c_mkdir_p(path : String) -> Int32 = "mbt_posix_mkdir_p"

///|
#borrow(path)
extern "C" fn c_remove_file(path : String) -> Int32 = "mbt_posix_remove_file"

///|
#borrow(path)
extern "C" fn c_dir_open(path : String) -> DirBox = "mbt_posix_dir_open"

///|
#borrow(box)
extern "C" fn c_dir_is_open(box : DirBox) -> Int32 = "mbt_posix_dir_is_open"

///|
#borrow(box)
extern "C" fn c_dir_next(box : DirBox) -> String = "mbt_posix_dir_next"

///|
#borrow(box)
extern "C" fn c_dir_close(box : DirBox) -> Unit = "mbt_posix_dir_close"

///|
#borrow(host)
extern "C" fn c_socket_connect_ipv4(host : String, port : Int32) -> FdBox = "mbt_posix_socket_connect_ipv4"

///|
#borrow(path)
extern "C" fn c_socket_connect_unix(path : String) -> FdBox = "mbt_posix_socket_connect_unix"

///|
#borrow(box, buf)
extern "C" fn c_fd_read(
  box : FdBox,
  buf : FixedArray[Byte],
  off : Int32,
  len : Int32,
) -> Int32 = "mbt_posix_fd_read"

///|
#borrow(box, data)
extern "C" fn c_socket_write_all(
  box : FdBox,
  data : Bytes,
  off : Int32,
  len : Int32,
) -> Int32 = "mbt_posix_socket_write_all"

///|
extern "C" fn c_pty_open() -> FdBox = "mbt_posix_pty_open"

///|
#borrow(box)
extern "C" fn c_pty_pts_name(box : FdBox) -> String = "mbt_posix_pty_pts_name"

///|
#borrow(box, data)
extern "C" fn c_pty_write(
  box : FdBox,
  data : Bytes,
  off : Int32,
  len : Int32,
) -> Int32 = "mbt_posix_pty_write"

///|
#borrow(box)
extern "C" fn c_pty_set_winsize(
  box : FdBox,
  cols : Int32,
  rows : Int32,
) -> Int32 = "mbt_posix_pty_set_winsize"

///|
fn raise_errno(err : Int32) -> Unit raise PosixError {
  raise PosixError(errno=err, message=c_strerror(err))
}

///|
fn check_last_errno() -> Unit raise PosixError {
  let err = c_last_errno()
  if err != 0 {
    raise_errno(err)
  }
}

///|
/// Read the entire file at `path` into `Bytes`.
pub fn read_file_bytes(path : String) -> Bytes raise PosixError {
  defer c_keep_alive_string(path)
  let data = c_read_file_bytes(path)
  check_last_errno()
  data
}

///|
/// Write `data` (or slice) atomically/sequentially to `path`, creating or truncating it (`0644`).
pub fn write_file_bytes(
  path : String,
  data : BytesView,
) -> Unit raise PosixError {
  let raw = data.data()
  defer c_keep_alive_string(path)
  defer c_keep_alive_bytes(raw)
  let err = c_write_file_bytes(path, raw, data.start_offset(), data.length())
  if err != 0 {
    raise_errno(err)
  }
}

///|
/// Return `true` when `path` exists (`stat(2)` succeeds).
pub fn file_exists(path : String) -> Bool {
  defer c_keep_alive_string(path)
  c_file_exists(path) != 0
}

///|
/// Return `true` when `path` exists and is a directory.
pub fn is_dir(path : String) -> Bool {
  defer c_keep_alive_string(path)
  c_is_dir(path) != 0
}

///|
/// Recursively create directory `path` and any missing parent directories (`0755`).
pub fn mkdir_p(path : String) -> Unit raise PosixError {
  defer c_keep_alive_string(path)
  let err = c_mkdir_p(path)
  if err != 0 {
    raise_errno(err)
  }
}

///|
/// Remove the regular file or symlink at `path` (`unlink(2)`).
pub fn remove_file(path : String) -> Unit raise PosixError {
  defer c_keep_alive_string(path)
  let err = c_remove_file(path)
  if err != 0 {
    raise_errno(err)
  }
}

///|
/// List entry names inside directory `path` (excluding `.` and `..`), sorted.
pub fn list_dir(path : String) -> Array[String] raise PosixError {
  defer c_keep_alive_string(path)
  let d = c_dir_open(path)
  defer c_dir_close(d)
  defer c_keep_alive_dir(d)
  if c_dir_is_open(d) == 0 {
    let err = c_last_errno()
    raise_errno(if err != 0 { err } else { 2 })
  }
  let out : Array[String] = []
  while true {
    let name = c_dir_next(d)
    if name.is_empty() {
      check_last_errno()
      break
    }
    out.push(name)
  }
  out.sort()
  out
}

///|
/// Connected POSIX stream socket (`AF_INET` or `AF_UNIX`), closed automatically on GC or via `close()`.
pub struct SocketFd {
  priv box : FdBox
}

///|
/// Open a blocking TCP IPv4 connection to `host:port`.
pub fn SocketFd::connect_ipv4(
  host : String,
  port : Int32,
) -> SocketFd raise PosixError {
  defer c_keep_alive_string(host)
  let box = c_socket_connect_ipv4(host, port)
  if c_fd_get(box) < 0 {
    let err = c_last_errno()
    raise_errno(if err != 0 { err } else { 111 })
  }
  { box, }
}

///|
/// Open a blocking Unix domain stream socket connection to `path`.
pub fn SocketFd::connect_unix(path : String) -> SocketFd raise PosixError {
  defer c_keep_alive_string(path)
  let box = c_socket_connect_unix(path)
  if c_fd_get(box) < 0 {
    let err = c_last_errno()
    raise_errno(if err != 0 { err } else { 111 })
  }
  { box, }
}

///|
/// Return the underlying OS file descriptor, or `-1` if closed.
pub fn SocketFd::fd(self : SocketFd) -> Int32 {
  defer c_keep_alive_fd(self.box)
  c_fd_get(self.box)
}

///|
/// Read up to `max_len` bytes into `buf` at `offset`, returning `0` on EOF.
pub fn SocketFd::read_some(
  self : SocketFd,
  buf : FixedArray[Byte],
  offset~ : Int32 = 0,
  max_len? : Int32,
) -> Int32 raise PosixError {
  let eff_len = match max_len {
    Some(n) => n
    None => buf.length() - offset
  }
  if offset < 0 || eff_len < 0 || offset + eff_len > buf.length() {
    raise_errno(22)
  }
  defer c_keep_alive_fd(self.box)
  defer c_keep_alive_fixed_bytes(buf)
  let n = c_fd_read(self.box, buf, offset, eff_len)
  if n < 0 {
    let err = c_last_errno()
    raise_errno(if err != 0 { err } else { 5 })
  }
  n
}

///|
/// Read all remaining bytes until EOF from `self`.
pub fn SocketFd::read_all(self : SocketFd) -> Bytes raise PosixError {
  let chunk : FixedArray[Byte] = FixedArray::make(4096, b'\x00')
  let acc : Array[Byte] = []
  while true {
    let n = self.read_some(chunk)
    if n == 0 {
      break
    }
    for i in 0..<n {
      acc.push(chunk[i])
    }
  }
  Bytes::from_array(acc)
}

///|
/// Write the entire `data` slice to `self`.
pub fn SocketFd::write_all(
  self : SocketFd,
  data : BytesView,
) -> Unit raise PosixError {
  let raw = data.data()
  defer c_keep_alive_fd(self.box)
  defer c_keep_alive_bytes(raw)
  let err = c_socket_write_all(
    self.box,
    raw,
    data.start_offset(),
    data.length(),
  )
  if err != 0 {
    raise_errno(err)
  }
}

///|
/// Close the socket file descriptor (idempotent).
pub fn SocketFd::close(self : SocketFd) -> Unit {
  defer c_keep_alive_fd(self.box)
  c_fd_close(self.box)
}

///|
/// Connect to IPv4 `host:port`, pass the socket to `f`, and close it via `defer`.
pub fn[R] SocketFd::with_ipv4(
  host : String,
  port : Int32,
  f : (SocketFd) -> R raise?,
) -> R raise {
  let sock = SocketFd::connect_ipv4(host, port)
  defer sock.close()
  f(sock)
}

///|
/// Connect to Unix socket `path`, pass the socket to `f`, and close it via `defer`.
pub fn[R] SocketFd::with_unix(
  path : String,
  f : (SocketFd) -> R raise?,
) -> R raise {
  let sock = SocketFd::connect_unix(path)
  defer sock.close()
  f(sock)
}

///|
/// POSIX pseudo-terminal master file descriptor, closed automatically on GC or via `close()`.
pub struct PtyMaster {
  priv box : FdBox
}

///|
/// Open a new unlocked POSIX pseudo-terminal master (`posix_openpt` + `grantpt` + `unlockpt`).
pub fn PtyMaster::open() -> PtyMaster raise PosixError {
  let box = c_pty_open()
  if c_fd_get(box) < 0 {
    let err = c_last_errno()
    raise_errno(if err != 0 { err } else { 5 })
  }
  { box, }
}

///|
/// Return the master file descriptor, or `-1` if closed.
pub fn PtyMaster::fd(self : PtyMaster) -> Int32 {
  defer c_keep_alive_fd(self.box)
  c_fd_get(self.box)
}

///|
/// Return the slave TTY device path (for example `/dev/pts/3`), or `""` if closed.
pub fn PtyMaster::pts_name(self : PtyMaster) -> String {
  defer c_keep_alive_fd(self.box)
  c_pty_pts_name(self.box)
}

///|
/// Read available bytes from the PTY master into `buf` (returns bytes read).
pub fn PtyMaster::read(
  self : PtyMaster,
  buf : FixedArray[Byte],
) -> Int32 raise PosixError {
  defer c_keep_alive_fd(self.box)
  defer c_keep_alive_fixed_bytes(buf)
  let n = c_fd_read(self.box, buf, 0, buf.length())
  if n < 0 {
    let err = c_last_errno()
    raise_errno(if err != 0 { err } else { 5 })
  }
  n
}

///|
/// Write `data` (or slice) to the PTY master, returning the number of bytes written.
pub fn PtyMaster::write(
  self : PtyMaster,
  data : BytesView,
) -> Int32 raise PosixError {
  let raw = data.data()
  defer c_keep_alive_fd(self.box)
  defer c_keep_alive_bytes(raw)
  let n = c_pty_write(self.box, raw, data.start_offset(), data.length())
  if n < 0 {
    let err = c_last_errno()
    raise_errno(if err != 0 { err } else { 5 })
  }
  n
}

///|
/// Set the terminal window size (`TIOCSWINSZ`) on the PTY.
pub fn PtyMaster::set_winsize(
  self : PtyMaster,
  cols~ : Int32,
  rows~ : Int32,
) -> Unit raise PosixError {
  defer c_keep_alive_fd(self.box)
  let err = c_pty_set_winsize(self.box, cols, rows)
  if err != 0 {
    raise_errno(err)
  }
}

///|
/// Close the PTY master file descriptor (idempotent).
pub fn PtyMaster::close(self : PtyMaster) -> Unit {
  defer c_keep_alive_fd(self.box)
  c_fd_close(self.box)
}
