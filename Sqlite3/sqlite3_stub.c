/*
 * Lazy dlopen/dlsym C shim for SQLite 3 (ZERO -lsqlite3 link flags, ZERO
 * <sqlite3.h> include). Keeps headless ELF binaries free of extra DT_NEEDED
 * entries and allows macOS->Linux zig cc cross-builds with no libsqlite3-dev
 * in sysroot.
 */
#define _GNU_SOURCE
#include <dlfcn.h>
#include <limits.h>
#include <moonbit.h>
#include <pthread.h>
#include <stddef.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

int32_t linux_gil_release(void);
void linux_gil_restore_ptr(int32_t *token);
#define LINUX_GIL_RELEASE_SCOPE                                                \
  int32_t linux_gil_tok_ __attribute__((cleanup(linux_gil_restore_ptr),        \
                                        unused)) = linux_gil_release()

char *linux_string_to_utf8(moonbit_string_t s);
moonbit_string_t linux_utf8_to_string_nonnull(const char *p,
                                              int32_t free_after);
const void *linux_bytes_ptr(moonbit_bytes_t b);
size_t linux_bytes_len(moonbit_bytes_t b);

#define MBT_SQLITE_OK 0
#define MBT_SQLITE_ERROR 1
#define MBT_SQLITE_MISUSE 21
#define MBT_SQLITE_ROW 100
#define MBT_SQLITE_DONE 101

#define MBT_SQLITE_OPEN_READONLY 0x00000001
#define MBT_SQLITE_OPEN_READWRITE 0x00000002
#define MBT_SQLITE_OPEN_CREATE 0x00000004

#define MBT_SQLITE_TRANSIENT ((void (*)(void *))(-1))

typedef struct {
  int ready;
  char load_err[256];
  void *handle;

  const char *(*libversion)(void);
  int (*open_v2)(const char *filename, void **ppDb, int flags,
                 const char *zVfs);
  int (*close)(void *db);
  int (*close_v2)(void *db);
  int (*errcode)(void *db);
  const char *(*errmsg)(void *db);
  const char *(*errstr)(int code);
  int (*exec)(void *db, const char *sql,
              int (*callback)(void *, int, char **, char **), void *arg,
              char **errmsg);
  void (*free)(void *ptr);
  int (*changes)(void *db);
  int64_t (*last_insert_rowid)(void *db);

  int (*prepare_v2)(void *db, const char *zSql, int nByte, void **ppStmt,
                    const char **pzTail);
  int (*finalize)(void *pStmt);
  int (*reset)(void *pStmt);
  int (*step)(void *pStmt);
  void *(*db_handle)(void *pStmt);

  int (*bind_null)(void *pStmt, int idx);
  int (*bind_int64)(void *pStmt, int idx, int64_t val);
  int (*bind_double)(void *pStmt, int idx, double val);
  int (*bind_text)(void *pStmt, int idx, const char *val, int nBytes,
                   void (*destructor)(void *));
  int (*bind_blob)(void *pStmt, int idx, const void *val, int nBytes,
                   void (*destructor)(void *));

  int (*column_count)(void *pStmt);
  const char *(*column_name)(void *pStmt, int iCol);
  int (*column_type)(void *pStmt, int iCol);
  int64_t (*column_int64)(void *pStmt, int iCol);
  double (*column_double)(void *pStmt, int iCol);
  const unsigned char *(*column_text)(void *pStmt, int iCol);
  const void *(*column_blob)(void *pStmt, int iCol);
  int (*column_bytes)(void *pStmt, int iCol);
} mbt_sqlite_api_t;

static mbt_sqlite_api_t s_api;
static pthread_once_t s_api_once = PTHREAD_ONCE_INIT;

static int load_req_sym(void *lib, void **out, const char *name) {
  (void)dlerror();
  void *sym = dlsym(lib, name);
  if (sym == NULL) {
    snprintf(s_api.load_err, sizeof(s_api.load_err),
             "sqlite3 symbol not found: %s", name);
    return 0;
  }
  *out = sym;
  return 1;
}

static void load_opt_sym(void *lib, void **out, const char *name) {
  (void)dlerror();
  *out = dlsym(lib, name);
}

static void mbt_sqlite_init_once(void) {
  static const char *const bare_names[] = {
      "libsqlite3.so.0",
      "libsqlite3.so",
      "libsqlite3.dylib",
  };
  static const char *const fallback_paths[] = {
      "/usr/lib/aarch64-linux-gnu/libsqlite3.so.0",
      "/usr/lib/x86_64-linux-gnu/libsqlite3.so.0",
      "/lib/aarch64-linux-gnu/libsqlite3.so.0",
      "/lib/x86_64-linux-gnu/libsqlite3.so.0",
      "/usr/lib/libsqlite3.dylib",
  };

  void *lib = NULL;
  const char *last_err = NULL;

  for (size_t i = 0; i < sizeof(bare_names) / sizeof(bare_names[0]); i++) {
    (void)dlerror();
    lib = dlopen(bare_names[i], RTLD_LAZY | RTLD_LOCAL);
    if (lib != NULL) {
      break;
    }
    last_err = dlerror();
  }

  if (lib == NULL) {
    for (size_t i = 0; i < sizeof(fallback_paths) / sizeof(fallback_paths[0]);
         i++) {
      (void)dlerror();
      lib = dlopen(fallback_paths[i], RTLD_LAZY | RTLD_LOCAL);
      if (lib != NULL) {
        break;
      }
      last_err = dlerror();
    }
  }

  if (lib == NULL) {
    snprintf(s_api.load_err, sizeof(s_api.load_err),
             "failed to dlopen libsqlite3: %s",
             last_err != NULL ? last_err : "not found");
    return;
  }

  s_api.handle = lib;

  int ok = 1;
  ok = ok && load_req_sym(lib, (void **)&s_api.libversion, "sqlite3_libversion");
  ok = ok && load_req_sym(lib, (void **)&s_api.open_v2, "sqlite3_open_v2");
  ok = ok && load_req_sym(lib, (void **)&s_api.close, "sqlite3_close");
  ok = ok && load_req_sym(lib, (void **)&s_api.errcode, "sqlite3_errcode");
  ok = ok && load_req_sym(lib, (void **)&s_api.errmsg, "sqlite3_errmsg");
  ok = ok && load_req_sym(lib, (void **)&s_api.exec, "sqlite3_exec");
  ok = ok && load_req_sym(lib, (void **)&s_api.free, "sqlite3_free");
  ok = ok && load_req_sym(lib, (void **)&s_api.changes, "sqlite3_changes");
  ok = ok && load_req_sym(lib, (void **)&s_api.last_insert_rowid,
                          "sqlite3_last_insert_rowid");
  ok = ok && load_req_sym(lib, (void **)&s_api.prepare_v2, "sqlite3_prepare_v2");
  ok = ok && load_req_sym(lib, (void **)&s_api.finalize, "sqlite3_finalize");
  ok = ok && load_req_sym(lib, (void **)&s_api.reset, "sqlite3_reset");
  ok = ok && load_req_sym(lib, (void **)&s_api.step, "sqlite3_step");
  ok = ok && load_req_sym(lib, (void **)&s_api.bind_null, "sqlite3_bind_null");
  ok = ok && load_req_sym(lib, (void **)&s_api.bind_int64, "sqlite3_bind_int64");
  ok = ok &&
       load_req_sym(lib, (void **)&s_api.bind_double, "sqlite3_bind_double");
  ok = ok && load_req_sym(lib, (void **)&s_api.bind_text, "sqlite3_bind_text");
  ok = ok && load_req_sym(lib, (void **)&s_api.bind_blob, "sqlite3_bind_blob");
  ok = ok &&
       load_req_sym(lib, (void **)&s_api.column_count, "sqlite3_column_count");
  ok = ok &&
       load_req_sym(lib, (void **)&s_api.column_name, "sqlite3_column_name");
  ok = ok &&
       load_req_sym(lib, (void **)&s_api.column_type, "sqlite3_column_type");
  ok = ok &&
       load_req_sym(lib, (void **)&s_api.column_int64, "sqlite3_column_int64");
  ok = ok && load_req_sym(lib, (void **)&s_api.column_double,
                          "sqlite3_column_double");
  ok = ok &&
       load_req_sym(lib, (void **)&s_api.column_text, "sqlite3_column_text");
  ok = ok &&
       load_req_sym(lib, (void **)&s_api.column_blob, "sqlite3_column_blob");
  ok = ok &&
       load_req_sym(lib, (void **)&s_api.column_bytes, "sqlite3_column_bytes");

  load_opt_sym(lib, (void **)&s_api.close_v2, "sqlite3_close_v2");
  load_opt_sym(lib, (void **)&s_api.errstr, "sqlite3_errstr");
  load_opt_sym(lib, (void **)&s_api.db_handle, "sqlite3_db_handle");

  s_api.ready = ok ? 1 : 0;
}

static int mbt_sqlite_ensure_loaded(void) {
  pthread_once(&s_api_once, mbt_sqlite_init_once);
  return s_api.ready;
}

/* --- Thread-local error stashing ---------------------------------------- */

static _Thread_local int32_t s_err_code = 0;
static _Thread_local char *s_err_msg = NULL;

static void mbt_sqlite_clear_err(void) {
  free(s_err_msg);
  s_err_msg = NULL;
  s_err_code = 0;
}

static void mbt_sqlite_stash_err(int32_t code, const char *msg) {
  mbt_sqlite_clear_err();
  s_err_code = code;
  const char *text = msg;
  if ((text == NULL || text[0] == '\0') && s_api.errstr != NULL) {
    text = s_api.errstr(code);
  }
  s_err_msg = strdup(text != NULL ? text : "sqlite3 error");
}

static void mbt_sqlite_stash_db_err(void *db, int32_t code) {
  const char *msg = NULL;
  if (db != NULL && s_api.errmsg != NULL) {
    msg = s_api.errmsg(db);
  }
  mbt_sqlite_stash_err(code, msg);
}

static void mbt_sqlite_stash_stmt_err(void *stmt, int32_t code) {
  void *db = NULL;
  if (stmt != NULL && s_api.db_handle != NULL) {
    db = s_api.db_handle(stmt);
  }
  if (db != NULL) {
    mbt_sqlite_stash_db_err(db, code);
  } else {
    mbt_sqlite_stash_err(code, NULL);
  }
}

MOONBIT_FFI_EXPORT int32_t mbt_sqlite_last_err_code(void) {
  return s_err_code;
}

MOONBIT_FFI_EXPORT moonbit_string_t mbt_sqlite_take_err_msg(void) {
  moonbit_string_t out =
      s_err_msg != NULL ? linux_utf8_to_string_nonnull(s_err_msg, 0)
                        : moonbit_make_string_raw(0);
  mbt_sqlite_clear_err();
  return out;
}

/* --- Managed Database & Statement handles ------------------------------- */

typedef struct {
  void *db;
} mbt_sqlite_db_t;

typedef struct {
  void *stmt;
} mbt_sqlite_stmt_t;

static void mbt_sqlite_db_finalize(void *p) {
  mbt_sqlite_db_t *h = (mbt_sqlite_db_t *)p;
  if (h->db != NULL) {
    void *db = h->db;
    h->db = NULL;
    LINUX_GIL_RELEASE_SCOPE;
    if (s_api.close_v2 != NULL) {
      s_api.close_v2(db);
    } else if (s_api.close != NULL) {
      s_api.close(db);
    }
  }
}

static void mbt_sqlite_stmt_finalize(void *p) {
  mbt_sqlite_stmt_t *h = (mbt_sqlite_stmt_t *)p;
  if (h->stmt != NULL) {
    void *stmt = h->stmt;
    h->stmt = NULL;
    LINUX_GIL_RELEASE_SCOPE;
    if (s_api.finalize != NULL) {
      s_api.finalize(stmt);
    }
  }
}

MOONBIT_FFI_EXPORT int32_t mbt_sqlite_is_null(void *p) { return p == NULL; }

MOONBIT_FFI_EXPORT void *mbt_sqlite_assume_handle(void *p) { return p; }

MOONBIT_FFI_EXPORT void mbt_sqlite_keep_alive(void *p) { (void)p; }

/* --- Public FFI entrypoints --------------------------------------------- */

MOONBIT_FFI_EXPORT moonbit_string_t mbt_sqlite_version(void) {
  if (!mbt_sqlite_ensure_loaded()) {
    return moonbit_make_string_raw(0);
  }
  const char *ver = s_api.libversion();
  return linux_utf8_to_string_nonnull(ver, 0);
}

static void *mbt_sqlite_open_with_flags(moonbit_string_t path, int32_t flags) {
  if (!mbt_sqlite_ensure_loaded()) {
    mbt_sqlite_stash_err(MBT_SQLITE_ERROR, s_api.load_err);
    return NULL;
  }
  char *u = linux_string_to_utf8(path);
  if (u == NULL) {
    mbt_sqlite_stash_err(MBT_SQLITE_MISUSE, "invalid database path");
    return NULL;
  }
  void *db = NULL;
  int rc = 0;
  {
    LINUX_GIL_RELEASE_SCOPE;
    rc = s_api.open_v2(u, &db, (int)flags, NULL);
  }
  free(u);
  if (rc != MBT_SQLITE_OK || db == NULL) {
    mbt_sqlite_stash_db_err(db, rc != MBT_SQLITE_OK ? rc : MBT_SQLITE_ERROR);
    if (db != NULL) {
      LINUX_GIL_RELEASE_SCOPE;
      if (s_api.close_v2 != NULL) {
        s_api.close_v2(db);
      } else {
        s_api.close(db);
      }
    }
    return NULL;
  }
  mbt_sqlite_db_t *h = (mbt_sqlite_db_t *)moonbit_make_external_object(
      mbt_sqlite_db_finalize, sizeof(mbt_sqlite_db_t));
  h->db = db;
  return h;
}

MOONBIT_FFI_EXPORT void *mbt_sqlite_open(moonbit_string_t path) {
  return mbt_sqlite_open_with_flags(
      path, MBT_SQLITE_OPEN_READWRITE | MBT_SQLITE_OPEN_CREATE);
}

MOONBIT_FFI_EXPORT void *mbt_sqlite_open_readonly(moonbit_string_t path) {
  return mbt_sqlite_open_with_flags(path, MBT_SQLITE_OPEN_READONLY);
}

MOONBIT_FFI_EXPORT void *mbt_sqlite_open_memory(void) {
  if (!mbt_sqlite_ensure_loaded()) {
    mbt_sqlite_stash_err(MBT_SQLITE_ERROR, s_api.load_err);
    return NULL;
  }
  void *db = NULL;
  int rc = 0;
  {
    LINUX_GIL_RELEASE_SCOPE;
    rc = s_api.open_v2(":memory:", &db,
                       MBT_SQLITE_OPEN_READWRITE | MBT_SQLITE_OPEN_CREATE,
                       NULL);
  }
  if (rc != MBT_SQLITE_OK || db == NULL) {
    mbt_sqlite_stash_db_err(db, rc != MBT_SQLITE_OK ? rc : MBT_SQLITE_ERROR);
    if (db != NULL) {
      LINUX_GIL_RELEASE_SCOPE;
      if (s_api.close_v2 != NULL) {
        s_api.close_v2(db);
      } else {
        s_api.close(db);
      }
    }
    return NULL;
  }
  mbt_sqlite_db_t *h = (mbt_sqlite_db_t *)moonbit_make_external_object(
      mbt_sqlite_db_finalize, sizeof(mbt_sqlite_db_t));
  h->db = db;
  return h;
}

MOONBIT_FFI_EXPORT int32_t mbt_sqlite_close(void *db_h) {
  mbt_sqlite_db_t *h = (mbt_sqlite_db_t *)db_h;
  if (h == NULL || h->db == NULL) {
    return MBT_SQLITE_OK;
  }
  void *db = h->db;
  int rc = 0;
  {
    LINUX_GIL_RELEASE_SCOPE;
    if (s_api.close_v2 != NULL) {
      rc = s_api.close_v2(db);
    } else {
      rc = s_api.close(db);
    }
  }
  if (rc == MBT_SQLITE_OK) {
    h->db = NULL;
  } else {
    mbt_sqlite_stash_db_err(db, rc);
  }
  return rc;
}

MOONBIT_FFI_EXPORT int32_t mbt_sqlite_exec(void *db_h, moonbit_string_t sql) {
  mbt_sqlite_db_t *h = (mbt_sqlite_db_t *)db_h;
  if (h == NULL || h->db == NULL) {
    mbt_sqlite_stash_err(MBT_SQLITE_MISUSE, "database is closed");
    return MBT_SQLITE_MISUSE;
  }
  char *u = linux_string_to_utf8(sql);
  if (u == NULL) {
    mbt_sqlite_stash_err(MBT_SQLITE_MISUSE, "invalid SQL string");
    return MBT_SQLITE_MISUSE;
  }
  char *err_msg = NULL;
  int rc = 0;
  {
    LINUX_GIL_RELEASE_SCOPE;
    rc = s_api.exec(h->db, u, NULL, NULL, &err_msg);
  }
  free(u);
  if (rc != MBT_SQLITE_OK) {
    if (err_msg != NULL) {
      mbt_sqlite_stash_err(rc, err_msg);
    } else {
      mbt_sqlite_stash_db_err(h->db, rc);
    }
  }
  if (err_msg != NULL) {
    s_api.free(err_msg);
  }
  return rc;
}

MOONBIT_FFI_EXPORT void *mbt_sqlite_prepare(void *db_h, moonbit_string_t sql) {
  mbt_sqlite_db_t *h = (mbt_sqlite_db_t *)db_h;
  if (h == NULL || h->db == NULL) {
    mbt_sqlite_stash_err(MBT_SQLITE_MISUSE, "database is closed");
    return NULL;
  }
  char *u = linux_string_to_utf8(sql);
  if (u == NULL) {
    mbt_sqlite_stash_err(MBT_SQLITE_MISUSE, "invalid SQL string");
    return NULL;
  }
  size_t len = strlen(u);
  if (len > (size_t)INT_MAX) {
    free(u);
    mbt_sqlite_stash_err(MBT_SQLITE_MISUSE, "SQL string too large");
    return NULL;
  }
  void *stmt = NULL;
  int rc = 0;
  {
    LINUX_GIL_RELEASE_SCOPE;
    rc = s_api.prepare_v2(h->db, u, (int)len, &stmt, NULL);
  }
  free(u);
  if (rc != MBT_SQLITE_OK) {
    mbt_sqlite_stash_db_err(h->db, rc);
    if (stmt != NULL) {
      LINUX_GIL_RELEASE_SCOPE;
      s_api.finalize(stmt);
    }
    return NULL;
  }
  if (stmt == NULL) {
    mbt_sqlite_stash_err(MBT_SQLITE_MISUSE, "empty or comment-only SQL");
    return NULL;
  }
  mbt_sqlite_stmt_t *sh = (mbt_sqlite_stmt_t *)moonbit_make_external_object(
      mbt_sqlite_stmt_finalize, sizeof(mbt_sqlite_stmt_t));
  sh->stmt = stmt;
  return sh;
}

MOONBIT_FFI_EXPORT int32_t mbt_sqlite_changes(void *db_h) {
  mbt_sqlite_db_t *h = (mbt_sqlite_db_t *)db_h;
  if (h == NULL || h->db == NULL || !mbt_sqlite_ensure_loaded()) {
    return 0;
  }
  return s_api.changes(h->db);
}

MOONBIT_FFI_EXPORT int64_t mbt_sqlite_last_insert_rowid(void *db_h) {
  mbt_sqlite_db_t *h = (mbt_sqlite_db_t *)db_h;
  if (h == NULL || h->db == NULL || !mbt_sqlite_ensure_loaded()) {
    return 0;
  }
  return s_api.last_insert_rowid(h->db);
}

MOONBIT_FFI_EXPORT moonbit_string_t mbt_sqlite_errmsg(void *db_h) {
  mbt_sqlite_db_t *h = (mbt_sqlite_db_t *)db_h;
  if (h == NULL || h->db == NULL || !mbt_sqlite_ensure_loaded()) {
    return linux_utf8_to_string_nonnull("database is closed", 0);
  }
  return linux_utf8_to_string_nonnull(s_api.errmsg(h->db), 0);
}

MOONBIT_FFI_EXPORT int32_t mbt_sqlite_bind_null(void *stmt_h, int32_t idx) {
  mbt_sqlite_stmt_t *h = (mbt_sqlite_stmt_t *)stmt_h;
  if (h == NULL || h->stmt == NULL) {
    mbt_sqlite_stash_err(MBT_SQLITE_MISUSE, "statement is finalized");
    return MBT_SQLITE_MISUSE;
  }
  int rc = s_api.bind_null(h->stmt, (int)idx);
  if (rc != MBT_SQLITE_OK) {
    mbt_sqlite_stash_stmt_err(h->stmt, rc);
  }
  return rc;
}

MOONBIT_FFI_EXPORT int32_t mbt_sqlite_bind_int64(void *stmt_h, int32_t idx,
                                                 int64_t val) {
  mbt_sqlite_stmt_t *h = (mbt_sqlite_stmt_t *)stmt_h;
  if (h == NULL || h->stmt == NULL) {
    mbt_sqlite_stash_err(MBT_SQLITE_MISUSE, "statement is finalized");
    return MBT_SQLITE_MISUSE;
  }
  int rc = s_api.bind_int64(h->stmt, (int)idx, val);
  if (rc != MBT_SQLITE_OK) {
    mbt_sqlite_stash_stmt_err(h->stmt, rc);
  }
  return rc;
}

MOONBIT_FFI_EXPORT int32_t mbt_sqlite_bind_double(void *stmt_h, int32_t idx,
                                                  double val) {
  mbt_sqlite_stmt_t *h = (mbt_sqlite_stmt_t *)stmt_h;
  if (h == NULL || h->stmt == NULL) {
    mbt_sqlite_stash_err(MBT_SQLITE_MISUSE, "statement is finalized");
    return MBT_SQLITE_MISUSE;
  }
  int rc = s_api.bind_double(h->stmt, (int)idx, val);
  if (rc != MBT_SQLITE_OK) {
    mbt_sqlite_stash_stmt_err(h->stmt, rc);
  }
  return rc;
}

MOONBIT_FFI_EXPORT int32_t mbt_sqlite_bind_text(void *stmt_h, int32_t idx,
                                                moonbit_string_t val) {
  mbt_sqlite_stmt_t *h = (mbt_sqlite_stmt_t *)stmt_h;
  if (h == NULL || h->stmt == NULL) {
    mbt_sqlite_stash_err(MBT_SQLITE_MISUSE, "statement is finalized");
    return MBT_SQLITE_MISUSE;
  }
  char *u = linux_string_to_utf8(val);
  if (u == NULL) {
    mbt_sqlite_stash_err(MBT_SQLITE_MISUSE, "invalid text value");
    return MBT_SQLITE_MISUSE;
  }
  size_t len = strlen(u);
  if (len > (size_t)INT_MAX) {
    free(u);
    mbt_sqlite_stash_err(MBT_SQLITE_MISUSE, "text value too large");
    return MBT_SQLITE_MISUSE;
  }
  int rc = s_api.bind_text(h->stmt, (int)idx, u, (int)len, MBT_SQLITE_TRANSIENT);
  free(u);
  if (rc != MBT_SQLITE_OK) {
    mbt_sqlite_stash_stmt_err(h->stmt, rc);
  }
  return rc;
}

MOONBIT_FFI_EXPORT int32_t mbt_sqlite_bind_blob(void *stmt_h, int32_t idx,
                                                moonbit_bytes_t val) {
  mbt_sqlite_stmt_t *h = (mbt_sqlite_stmt_t *)stmt_h;
  if (h == NULL || h->stmt == NULL) {
    mbt_sqlite_stash_err(MBT_SQLITE_MISUSE, "statement is finalized");
    return MBT_SQLITE_MISUSE;
  }
  const void *ptr = linux_bytes_ptr(val);
  size_t len = linux_bytes_len(val);
  if (len > (size_t)INT_MAX) {
    mbt_sqlite_stash_err(MBT_SQLITE_MISUSE, "blob value too large");
    return MBT_SQLITE_MISUSE;
  }
  static const uint8_t empty_blob = 0;
  const void *nonnull_ptr = (ptr != NULL && len > 0) ? ptr : &empty_blob;
  int rc = s_api.bind_blob(h->stmt, (int)idx, nonnull_ptr, (int)len,
                           MBT_SQLITE_TRANSIENT);
  if (rc != MBT_SQLITE_OK) {
    mbt_sqlite_stash_stmt_err(h->stmt, rc);
  }
  return rc;
}

MOONBIT_FFI_EXPORT int32_t mbt_sqlite_step(void *stmt_h) {
  mbt_sqlite_stmt_t *h = (mbt_sqlite_stmt_t *)stmt_h;
  if (h == NULL || h->stmt == NULL) {
    mbt_sqlite_stash_err(MBT_SQLITE_MISUSE, "statement is finalized");
    return MBT_SQLITE_MISUSE;
  }
  int rc = 0;
  {
    LINUX_GIL_RELEASE_SCOPE;
    rc = s_api.step(h->stmt);
  }
  if (rc != MBT_SQLITE_ROW && rc != MBT_SQLITE_DONE) {
    mbt_sqlite_stash_stmt_err(h->stmt, rc);
  }
  return rc;
}

MOONBIT_FFI_EXPORT int32_t mbt_sqlite_reset(void *stmt_h) {
  mbt_sqlite_stmt_t *h = (mbt_sqlite_stmt_t *)stmt_h;
  if (h == NULL || h->stmt == NULL) {
    mbt_sqlite_stash_err(MBT_SQLITE_MISUSE, "statement is finalized");
    return MBT_SQLITE_MISUSE;
  }
  int rc = s_api.reset(h->stmt);
  if (rc != MBT_SQLITE_OK) {
    mbt_sqlite_stash_stmt_err(h->stmt, rc);
  }
  return rc;
}

MOONBIT_FFI_EXPORT int32_t mbt_sqlite_finalize(void *stmt_h) {
  mbt_sqlite_stmt_t *h = (mbt_sqlite_stmt_t *)stmt_h;
  if (h == NULL || h->stmt == NULL) {
    return MBT_SQLITE_OK;
  }
  void *stmt = h->stmt;
  /* sqlite3_finalize always destroys the prepared statement even on error. */
  h->stmt = NULL;
  int rc = 0;
  {
    LINUX_GIL_RELEASE_SCOPE;
    rc = s_api.finalize(stmt);
  }
  if (rc != MBT_SQLITE_OK) {
    mbt_sqlite_stash_err(rc, NULL);
  }
  return rc;
}

MOONBIT_FFI_EXPORT int32_t mbt_sqlite_column_count(void *stmt_h) {
  mbt_sqlite_stmt_t *h = (mbt_sqlite_stmt_t *)stmt_h;
  if (h == NULL || h->stmt == NULL) {
    return 0;
  }
  return s_api.column_count(h->stmt);
}

MOONBIT_FFI_EXPORT moonbit_string_t mbt_sqlite_column_name(void *stmt_h,
                                                           int32_t col) {
  mbt_sqlite_stmt_t *h = (mbt_sqlite_stmt_t *)stmt_h;
  if (h == NULL || h->stmt == NULL) {
    return moonbit_make_string_raw(0);
  }
  const char *name = s_api.column_name(h->stmt, (int)col);
  return linux_utf8_to_string_nonnull(name, 0);
}

MOONBIT_FFI_EXPORT int32_t mbt_sqlite_column_type(void *stmt_h, int32_t col) {
  mbt_sqlite_stmt_t *h = (mbt_sqlite_stmt_t *)stmt_h;
  if (h == NULL || h->stmt == NULL) {
    return 5; /* SQLITE_NULL */
  }
  return s_api.column_type(h->stmt, (int)col);
}

MOONBIT_FFI_EXPORT int64_t mbt_sqlite_column_int64(void *stmt_h, int32_t col) {
  mbt_sqlite_stmt_t *h = (mbt_sqlite_stmt_t *)stmt_h;
  if (h == NULL || h->stmt == NULL) {
    return 0;
  }
  return s_api.column_int64(h->stmt, (int)col);
}

MOONBIT_FFI_EXPORT double mbt_sqlite_column_double(void *stmt_h, int32_t col) {
  mbt_sqlite_stmt_t *h = (mbt_sqlite_stmt_t *)stmt_h;
  if (h == NULL || h->stmt == NULL) {
    return 0.0;
  }
  return s_api.column_double(h->stmt, (int)col);
}

MOONBIT_FFI_EXPORT moonbit_string_t mbt_sqlite_column_text(void *stmt_h,
                                                           int32_t col) {
  mbt_sqlite_stmt_t *h = (mbt_sqlite_stmt_t *)stmt_h;
  if (h == NULL || h->stmt == NULL) {
    return moonbit_make_string_raw(0);
  }
  const unsigned char *txt = s_api.column_text(h->stmt, (int)col);
  if (txt == NULL) {
    return moonbit_make_string_raw(0);
  }
  return linux_utf8_to_string_nonnull((const char *)txt, 0);
}

MOONBIT_FFI_EXPORT moonbit_bytes_t mbt_sqlite_column_blob(void *stmt_h,
                                                          int32_t col) {
  mbt_sqlite_stmt_t *h = (mbt_sqlite_stmt_t *)stmt_h;
  if (h == NULL || h->stmt == NULL) {
    return moonbit_make_bytes_raw(0);
  }
  const void *ptr = s_api.column_blob(h->stmt, (int)col);
  int n = s_api.column_bytes(h->stmt, (int)col);
  if (ptr == NULL || n <= 0) {
    return moonbit_make_bytes_raw(0);
  }
  moonbit_bytes_t out = moonbit_make_bytes_raw((int32_t)n);
  memcpy(out, ptr, (size_t)n);
  return out;
}
