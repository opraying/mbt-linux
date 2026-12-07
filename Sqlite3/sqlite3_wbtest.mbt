///|
#borrow(db)
extern "C" fn c_sqlite_test_concurrent_db_close(
  db : DbHandle,
  iters : Int32,
) -> Int32 = "mbt_sqlite_test_concurrent_db_close"

///|
#borrow(stmt)
extern "C" fn c_sqlite_test_concurrent_stmt_finalize(
  stmt : StmtHandle,
  iters : Int32,
) -> Int32 = "mbt_sqlite_test_concurrent_stmt_finalize"

///|
test "sqlite3-wb: concurrent exec vs close and step vs finalize race cleanly" {
  let sub = @LinuxRuntime.on_timeout(5000, fn() { () }, once=true)
  for _ in 0..<8 {
    let db = Database::open_memory()
    db.exec("CREATE TABLE t (x INTEGER); INSERT INTO t VALUES (1), (2), (3);")
    let st = db.prepare("SELECT x FROM t;")
    assert_eq(c_sqlite_test_concurrent_stmt_finalize(st.handle, 200), 0)
    c_keep_alive_stmt(st.handle)
    assert_eq(c_sqlite_test_concurrent_db_close(db.handle, 200), 0)
    c_keep_alive_db(db.handle)
  }
  // Drop unclosed databases & statements under active GIL source to exercise
  // async background GC finalizer disposal without releasing GIL in finalizer.
  fn drop_unclosed() -> Unit raise {
    for _ in 0..<12 {
      let db = Database::open_memory()
      db.exec("CREATE TABLE u (v TEXT); INSERT INTO u VALUES ('ok');")
      let st = db.prepare("SELECT v FROM u;")
      assert_true(st.step())
      assert_eq(st.column_text(0), "ok")
    }
  }

  drop_unclosed()
  sub.cancel()
  let _ = @LinuxRuntime.main_iterate_pending()
}
