///|
/// - **Overlay**: c-procedural
///
/// Lazy `dlopen`/`dlsym` bindings to system `libsqlite3` (`libsqlite3.so.0` /
/// `libsqlite3.dylib`) with zero `-lsqlite3` link flags.

///|
pub const SQLITE_OK : Int32 = 0

///|
pub const SQLITE_INTEGER : Int32 = 1

///|
pub const SQLITE_FLOAT : Int32 = 2

///|
pub const SQLITE_TEXT : Int32 = 3

///|
pub const SQLITE_BLOB : Int32 = 4

///|
pub const SQLITE_NULL : Int32 = 5

///|
const SQLITE_ROW : Int32 = 100

///|
const SQLITE_DONE : Int32 = 101

///|
/// Error raised by `Database` and `Statement` operations on SQLite failures.
#derive(Eq, Debug)
pub suberror SqliteError {
  SqliteError(code~ : Int32, message~ : String)
}

///|
pub extend SqliteError with Eq::{equal, not_equal}

///|
pub extend SqliteError with @debug.Debug::{to_repr}

///|
pub impl Show for SqliteError with fn output(self, logger) {
  match self {
    SqliteError(code~, message~) =>
      logger.write_string("SqliteError(\{code}): \{message}")
  }
}

///|
pub extend SqliteError with Show::{output, to_string}

///|
type DbHandle

///|
type StmtHandle

///|
#external
priv type NullableRawHandle

///|
/// An open SQLite 3 database connection. Closed automatically on GC finalization
/// or explicitly via `Database::close`.
pub struct Database {
  priv handle : DbHandle
}

///|
/// A compiled SQLite 3 prepared statement. Holds a reference to its parent
/// `Database` and finalizes automatically on GC finalization or explicitly via
/// `Statement::finalize`.
pub struct Statement {
  priv db : Database
  priv handle : StmtHandle
}

///|
#borrow(p)
extern "C" fn c_is_null(p : NullableRawHandle) -> Bool = "mbt_sqlite_is_null"

///|
#borrow(p)
extern "C" fn c_assume_db(p : NullableRawHandle) -> DbHandle = "mbt_sqlite_assume_handle"

///|
#borrow(p)
extern "C" fn c_assume_stmt(p : NullableRawHandle) -> StmtHandle = "mbt_sqlite_assume_handle"

///|
#borrow(h)
extern "C" fn c_keep_alive_db(h : DbHandle) -> Unit = "mbt_sqlite_keep_alive"

///|
#borrow(h)
extern "C" fn c_keep_alive_stmt(h : StmtHandle) -> Unit = "mbt_sqlite_keep_alive"

///|
extern "C" fn c_last_err_code() -> Int32 = "mbt_sqlite_last_err_code"

///|
extern "C" fn c_take_err_msg() -> String = "mbt_sqlite_take_err_msg"

///|
extern "C" fn c_sqlite_version() -> String = "mbt_sqlite_version"

///|
#borrow(path)
extern "C" fn c_open(path : String) -> NullableRawHandle = "mbt_sqlite_open"

///|
#borrow(path)
extern "C" fn c_open_readonly(path : String) -> NullableRawHandle = "mbt_sqlite_open_readonly"

///|
extern "C" fn c_open_memory() -> NullableRawHandle = "mbt_sqlite_open_memory"

///|
#borrow(db)
extern "C" fn c_close(db : DbHandle) -> Int32 = "mbt_sqlite_close"

///|
#borrow(db, sql)
extern "C" fn c_exec(db : DbHandle, sql : String) -> Int32 = "mbt_sqlite_exec"

///|
#borrow(db, sql)
extern "C" fn c_prepare(db : DbHandle, sql : String) -> NullableRawHandle = "mbt_sqlite_prepare"

///|
#borrow(db)
extern "C" fn c_changes(db : DbHandle) -> Int32 = "mbt_sqlite_changes"

///|
#borrow(db)
extern "C" fn c_last_insert_rowid(db : DbHandle) -> Int64 = "mbt_sqlite_last_insert_rowid"

///|
#borrow(db)
extern "C" fn c_errmsg(db : DbHandle) -> String = "mbt_sqlite_errmsg"

///|
#borrow(stmt)
extern "C" fn c_bind_null(stmt : StmtHandle, idx : Int32) -> Int32 = "mbt_sqlite_bind_null"

///|
#borrow(stmt)
extern "C" fn c_bind_int64(
  stmt : StmtHandle,
  idx : Int32,
  val : Int64,
) -> Int32 = "mbt_sqlite_bind_int64"

///|
#borrow(stmt)
extern "C" fn c_bind_double(
  stmt : StmtHandle,
  idx : Int32,
  val : Double,
) -> Int32 = "mbt_sqlite_bind_double"

///|
#borrow(stmt, val)
extern "C" fn c_bind_text(
  stmt : StmtHandle,
  idx : Int32,
  val : String,
) -> Int32 = "mbt_sqlite_bind_text"

///|
#borrow(stmt, val)
extern "C" fn c_bind_blob(stmt : StmtHandle, idx : Int32, val : Bytes) -> Int32 = "mbt_sqlite_bind_blob"

///|
#borrow(stmt)
extern "C" fn c_step(stmt : StmtHandle) -> Int32 = "mbt_sqlite_step"

///|
#borrow(stmt)
extern "C" fn c_reset(stmt : StmtHandle) -> Int32 = "mbt_sqlite_reset"

///|
#borrow(stmt)
extern "C" fn c_finalize(stmt : StmtHandle) -> Int32 = "mbt_sqlite_finalize"

///|
#borrow(stmt)
extern "C" fn c_column_count(stmt : StmtHandle) -> Int32 = "mbt_sqlite_column_count"

///|
#borrow(stmt)
extern "C" fn c_column_name(stmt : StmtHandle, col : Int32) -> String = "mbt_sqlite_column_name"

///|
#borrow(stmt)
extern "C" fn c_column_type(stmt : StmtHandle, col : Int32) -> Int32 = "mbt_sqlite_column_type"

///|
#borrow(stmt)
extern "C" fn c_column_int64(stmt : StmtHandle, col : Int32) -> Int64 = "mbt_sqlite_column_int64"

///|
#borrow(stmt)
extern "C" fn c_column_double(stmt : StmtHandle, col : Int32) -> Double = "mbt_sqlite_column_double"

///|
#borrow(stmt)
extern "C" fn c_column_text(stmt : StmtHandle, col : Int32) -> String = "mbt_sqlite_column_text"

///|
#borrow(stmt)
extern "C" fn c_column_blob(stmt : StmtHandle, col : Int32) -> Bytes = "mbt_sqlite_column_blob"

///|
fn raise_stashed_error(fallback_code : Int32) -> Unit raise SqliteError {
  let code = c_last_err_code()
  let msg = c_take_err_msg()
  let eff_code = if code != 0 { code } else { fallback_code }
  raise SqliteError(code=eff_code, message=msg)
}

///|
fn check_rc(rc : Int32) -> Unit raise SqliteError {
  if rc != SQLITE_OK {
    let _ = c_last_err_code()
    let msg = c_take_err_msg()
    raise SqliteError(code=rc, message=msg)
  }
}

///|
/// Return the runtime SQLite library version string (e.g. `"3.45.1"`), or
/// `""` if `libsqlite3` could not be loaded via `dlopen`.
pub fn sqlite_version() -> String {
  c_sqlite_version()
}

///|
/// Open or create a read-write SQLite database at `path`.
pub fn Database::open(path : String) -> Database raise SqliteError {
  let raw = c_open(path)
  @LinuxRuntime.keep_alive_string(path)
  if c_is_null(raw) {
    raise_stashed_error(1)
  }
  { handle: c_assume_db(raw), }
}

///|
/// Open an existing SQLite database at `path` in read-only mode.
pub fn Database::open_readonly(path : String) -> Database raise SqliteError {
  let raw = c_open_readonly(path)
  @LinuxRuntime.keep_alive_string(path)
  if c_is_null(raw) {
    raise_stashed_error(1)
  }
  { handle: c_assume_db(raw), }
}

///|
/// Open a fresh private in-memory SQLite database (`:memory:`).
pub fn Database::open_memory() -> Database raise SqliteError {
  let raw = c_open_memory()
  if c_is_null(raw) {
    raise_stashed_error(1)
  }
  { handle: c_assume_db(raw), }
}

///|
/// Close the database connection (idempotent if already closed).
pub fn Database::close(self : Database) -> Unit raise SqliteError {
  let rc = c_close(self.handle)
  c_keep_alive_db(self.handle)
  check_rc(rc)
}

///|
/// Execute one or more semicolon-separated SQL statements that return no rows.
pub fn Database::exec(self : Database, sql : String) -> Unit raise SqliteError {
  let rc = c_exec(self.handle, sql)
  c_keep_alive_db(self.handle)
  @LinuxRuntime.keep_alive_string(sql)
  check_rc(rc)
}

///|
/// Compile a single SQL statement into a `Statement`.
pub fn Database::prepare(
  self : Database,
  sql : String,
) -> Statement raise SqliteError {
  let raw = c_prepare(self.handle, sql)
  c_keep_alive_db(self.handle)
  @LinuxRuntime.keep_alive_string(sql)
  if c_is_null(raw) {
    raise_stashed_error(1)
  }
  { db: self, handle: c_assume_stmt(raw), }
}

///|
/// Number of rows modified, inserted, or deleted by the most recently
/// completed `INSERT`, `UPDATE`, or `DELETE` statement on `self`.
pub fn Database::changes(self : Database) -> Int32 {
  let n = c_changes(self.handle)
  c_keep_alive_db(self.handle)
  n
}

///|
/// Rowid of the most recent successful `INSERT` into a rowid table on `self`.
pub fn Database::last_insert_rowid(self : Database) -> Int64 {
  let id = c_last_insert_rowid(self.handle)
  c_keep_alive_db(self.handle)
  id
}

///|
/// Most recent English-language error message for `self`.
pub fn Database::errmsg(self : Database) -> String {
  let msg = c_errmsg(self.handle)
  c_keep_alive_db(self.handle)
  msg
}

///|
/// Bind SQL `NULL` to 1-based parameter `index`.
pub fn Statement::bind_null(
  self : Statement,
  index : Int32,
) -> Unit raise SqliteError {
  let rc = c_bind_null(self.handle, index)
  c_keep_alive_stmt(self.handle)
  check_rc(rc)
}

///|
/// Bind a 64-bit signed integer to 1-based parameter `index`.
pub fn Statement::bind_int64(
  self : Statement,
  index : Int32,
  value : Int64,
) -> Unit raise SqliteError {
  let rc = c_bind_int64(self.handle, index, value)
  c_keep_alive_stmt(self.handle)
  check_rc(rc)
}

///|
/// Bind an IEEE-754 floating-point number to 1-based parameter `index`.
pub fn Statement::bind_double(
  self : Statement,
  index : Int32,
  value : Double,
) -> Unit raise SqliteError {
  let rc = c_bind_double(self.handle, index, value)
  c_keep_alive_stmt(self.handle)
  check_rc(rc)
}

///|
/// Bind a UTF-8 text string to 1-based parameter `index`.
pub fn Statement::bind_text(
  self : Statement,
  index : Int32,
  value : String,
) -> Unit raise SqliteError {
  let rc = c_bind_text(self.handle, index, value)
  c_keep_alive_stmt(self.handle)
  @LinuxRuntime.keep_alive_string(value)
  check_rc(rc)
}

///|
/// Bind a binary `Bytes` blob to 1-based parameter `index`.
pub fn Statement::bind_blob(
  self : Statement,
  index : Int32,
  value : Bytes,
) -> Unit raise SqliteError {
  let rc = c_bind_blob(self.handle, index, value)
  c_keep_alive_stmt(self.handle)
  @LinuxRuntime.keep_alive_bytes(value)
  check_rc(rc)
}

///|
/// Evaluate one step of `self`. Returns `true` when a result row is available
/// (`SQLITE_ROW`), or `false` when execution completes (`SQLITE_DONE`).
pub fn Statement::step(self : Statement) -> Bool raise SqliteError {
  let rc = c_step(self.handle)
  c_keep_alive_stmt(self.handle)
  if rc == SQLITE_ROW {
    true
  } else if rc == SQLITE_DONE {
    false
  } else {
    let _ = c_last_err_code()
    let msg = c_take_err_msg()
    raise SqliteError(code=rc, message=msg)
  }
}

///|
/// Reset `self` back to its initial state so it can be re-executed.
pub fn Statement::reset(self : Statement) -> Unit raise SqliteError {
  let rc = c_reset(self.handle)
  c_keep_alive_stmt(self.handle)
  check_rc(rc)
}

///|
/// Finalize `self` and release its native resources (idempotent).
pub fn Statement::finalize(self : Statement) -> Unit {
  let _ = c_finalize(self.handle)
  c_keep_alive_stmt(self.handle)
  let _ = self.db
}

///|
/// Return the number of columns in the result set of `self`.
pub fn Statement::column_count(self : Statement) -> Int32 {
  let n = c_column_count(self.handle)
  c_keep_alive_stmt(self.handle)
  n
}

///|
/// Return the name of 0-based result column `col`.
pub fn Statement::column_name(self : Statement, col : Int32) -> String {
  let name = c_column_name(self.handle, col)
  c_keep_alive_stmt(self.handle)
  name
}

///|
/// Return the SQLite storage class (`SQLITE_INTEGER`, `SQLITE_FLOAT`,
/// `SQLITE_TEXT`, `SQLITE_BLOB`, or `SQLITE_NULL`) of 0-based column `col`.
pub fn Statement::column_type(self : Statement, col : Int32) -> Int32 {
  let ty = c_column_type(self.handle, col)
  c_keep_alive_stmt(self.handle)
  ty
}

///|
/// Read 0-based column `col` as an `Int64`.
pub fn Statement::column_int64(self : Statement, col : Int32) -> Int64 {
  let v = c_column_int64(self.handle, col)
  c_keep_alive_stmt(self.handle)
  v
}

///|
/// Read 0-based column `col` as a `Double`.
pub fn Statement::column_double(self : Statement, col : Int32) -> Double {
  let v = c_column_double(self.handle, col)
  c_keep_alive_stmt(self.handle)
  v
}

///|
/// Read 0-based column `col` as a UTF-8 `String` (`""` when SQL `NULL`).
pub fn Statement::column_text(self : Statement, col : Int32) -> String {
  let v = c_column_text(self.handle, col)
  c_keep_alive_stmt(self.handle)
  v
}

///|
/// Read 0-based column `col` as `Bytes` (`b""` when SQL `NULL` or empty).
pub fn Statement::column_blob(self : Statement, col : Int32) -> Bytes {
  let v = c_column_blob(self.handle, col)
  c_keep_alive_stmt(self.handle)
  v
}
