///|
test "sqlite3: sqlite_version returns non-empty version string" {
  let ver = @Sqlite3.sqlite_version()
  assert_true(ver.length() > 0)
  assert_true(ver.contains("."))
}

///|
test "sqlite3: open_memory, exec, prepared statements, all column types & reset" {
  let db = @Sqlite3.Database::open_memory()
  db.exec(
    "CREATE TABLE items (id INTEGER PRIMARY KEY, count INTEGER, score REAL, label TEXT, data BLOB, note TEXT);",
  )

  let ins = db.prepare(
    "INSERT INTO items (count, score, label, data, note) VALUES (?1, ?2, ?3, ?4, ?5);",
  )
  let payload = Bytes::from_array([b'\x00', b'\x01', b'\x7f', b'\xff'])
  ins.bind_int64(1, 9007199254740993L)
  ins.bind_double(2, 3.25)
  ins.bind_text(3, "hello 世界")
  ins.bind_blob(4, payload)
  ins.bind_null(5)
  assert_false(ins.step())
  assert_eq(db.changes(), 1)
  assert_eq(db.last_insert_rowid(), 1L)

  // Reset and insert a second row with empty string and empty blob
  ins.reset()
  ins.bind_int64(1, -42L)
  ins.bind_double(2, -0.5)
  ins.bind_text(3, "")
  ins.bind_blob(4, b"")
  ins.bind_text(5, "second")
  assert_false(ins.step())
  assert_eq(db.changes(), 1)
  assert_eq(db.last_insert_rowid(), 2L)
  ins.finalize()
  // Idempotent finalize
  ins.finalize()

  let sel = db.prepare(
    "SELECT id, count, score, label, data, note FROM items ORDER BY id;",
  )
  assert_eq(sel.column_count(), 6)
  assert_eq(sel.column_name(0), "id")
  assert_eq(sel.column_name(1), "count")
  assert_eq(sel.column_name(2), "score")
  assert_eq(sel.column_name(3), "label")
  assert_eq(sel.column_name(4), "data")
  assert_eq(sel.column_name(5), "note")

  assert_true(sel.step())
  assert_eq(sel.column_type(0), @Sqlite3.SQLITE_INTEGER)
  assert_eq(sel.column_int64(0), 1L)
  assert_eq(sel.column_type(1), @Sqlite3.SQLITE_INTEGER)
  assert_eq(sel.column_int64(1), 9007199254740993L)
  assert_eq(sel.column_type(2), @Sqlite3.SQLITE_FLOAT)
  assert_eq(sel.column_double(2), 3.25)
  assert_eq(sel.column_type(3), @Sqlite3.SQLITE_TEXT)
  assert_eq(sel.column_text(3), "hello 世界")
  assert_eq(sel.column_type(4), @Sqlite3.SQLITE_BLOB)
  assert_eq(sel.column_blob(4), payload)
  assert_eq(sel.column_type(5), @Sqlite3.SQLITE_NULL)
  assert_eq(sel.column_text(5), "")

  assert_true(sel.step())
  assert_eq(sel.column_int64(0), 2L)
  assert_eq(sel.column_int64(1), -42L)
  assert_eq(sel.column_double(2), -0.5)
  assert_eq(sel.column_type(3), @Sqlite3.SQLITE_TEXT)
  assert_eq(sel.column_text(3), "")
  assert_eq(sel.column_type(4), @Sqlite3.SQLITE_BLOB)
  assert_eq(sel.column_blob(4), b"")
  assert_eq(sel.column_type(5), @Sqlite3.SQLITE_TEXT)
  assert_eq(sel.column_text(5), "second")

  assert_false(sel.step())
  sel.finalize()
  db.close()
  // Idempotent close
  db.close()
}

///|
extern "C" fn test_getpid() -> Int32 = "getpid"

///|
#borrow(path)
extern "C" fn test_unlink(path : Bytes) -> Int32 = "unlink"

///|
fn cstr_bytes(s : String) -> Bytes {
  @LinuxRuntime.utf8_cstr(s)
}

///|
test "sqlite3: temp file persistence and open_readonly" {
  let pid = test_getpid()
  let db_path = "/tmp/mbt_linux_sqlite3_test_\{pid}.db"
  ignore(test_unlink(cstr_bytes(db_path)))

  let db1 = @Sqlite3.Database::open(db_path)
  db1.exec("CREATE TABLE kv (k TEXT PRIMARY KEY, v TEXT);")
  let ins = db1.prepare("INSERT INTO kv (k, v) VALUES (?1, ?2);")
  ins.bind_text(1, "theme")
  ins.bind_text(2, "dark")
  assert_false(ins.step())
  ins.finalize()
  db1.close()

  let db2 = @Sqlite3.Database::open_readonly(db_path)
  let sel = db2.prepare("SELECT v FROM kv WHERE k = ?1;")
  sel.bind_text(1, "theme")
  assert_true(sel.step())
  assert_eq(sel.column_text(0), "dark")
  assert_false(sel.step())
  sel.finalize()

  // Writing to a readonly database raises SqliteError
  let write_failed = try {
    db2.exec("INSERT INTO kv (k, v) VALUES ('a', 'b');")
    false
  } catch {
    @Sqlite3.SqliteError(code~, message~) => {
      assert_true(code != 0)
      assert_true(message.length() > 0)
      true
    }
  }
  assert_true(write_failed)
  db2.close()
  ignore(test_unlink(cstr_bytes(db_path)))
}

///|
test "sqlite3: error cases (bad SQL, constraint violation, missing file, closed/finalized misuse)" {
  // Missing file with open_readonly
  let missing_err = try {
    let _ = @Sqlite3.Database::open_readonly(
      "/tmp/mbt_linux_sqlite3_does_not_exist_123456.db",
    )
    false
  } catch {
    @Sqlite3.SqliteError(code~, message~) => {
      assert_true(code != 0)
      assert_true(message.length() > 0)
      true
    }
  }
  assert_true(missing_err)

  let db = @Sqlite3.Database::open_memory()
  db.exec("CREATE TABLE uniq (id INTEGER PRIMARY KEY);")
  db.exec("INSERT INTO uniq (id) VALUES (1);")

  // Bad SQL on exec
  let bad_sql_err = try {
    db.exec("SELEC * FORM uniq;")
    false
  } catch {
    @Sqlite3.SqliteError(code~, message~) => {
      assert_true(code != 0)
      assert_true(message.length() > 0)
      assert_true(db.errmsg().length() > 0)
      true
    }
  }
  assert_true(bad_sql_err)

  // Constraint violation on prepared statement
  let ins = db.prepare("INSERT INTO uniq (id) VALUES (?1);")
  ins.bind_int64(1, 1L)
  let constraint_err = try {
    let _ = ins.step()
    false
  } catch {
    @Sqlite3.SqliteError(code~, message~) => {
      assert_true(code != 0)
      assert_true(message.length() > 0)
      true
    }
  }
  assert_true(constraint_err)

  // Using finalized statement raises SqliteError
  ins.finalize()
  let finalized_err = try {
    let _ = ins.step()
    false
  } catch {
    @Sqlite3.SqliteError(code~, ..) => code != 0
  }
  assert_true(finalized_err)

  // Using closed database raises SqliteError
  db.close()
  let closed_err = try {
    db.exec("SELECT 1;")
    false
  } catch {
    @Sqlite3.SqliteError(code~, ..) => code != 0
  }
  assert_true(closed_err)
}
