/*
 * Lazy dlopen/dlsym C shim for SQLite 3 (ZERO -lsqlite3 link flags, ZERO
 * <sqlite3.h> include). Keeps headless ELF binaries free of extra DT_NEEDED
 * entries and allows macOS->Linux zig cc cross-builds with no libsqlite3-dev
 * in sysroot.
 *
 * Concurrency & finalizer safety:
 * - Database and Statement handles own a malloc'd atomically-refcounted
 *   `inner` protected by a per-handle `pthread_mutex_t mu`.
 * - Fixed lock order everywhere: release MoonBit GIL BEFORE locking `mu`.
 * - GC finalizers NEVER release the GIL or call sqlite3_close / sqlite3_finalize
 *   synchronously; unclosed handles are handed to a background dispose worker.
 */
#define _GNU_SOURCE
#include <dlfcn.h>
#include <limits.h>
#include <moonbit.h>
#include <pthread.h>
#include <stdatomic.h>
#include <stddef.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include "../LinuxRuntime/runtime.h"

#define MBT_SQLITE_OK 0
#define MBT_SQLITE_ERROR 1
#define MBT_SQLITE_NOMEM 7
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

static char *mbt_sqlite_dup_cstr(const char *s) {
  if (s == NULL) {
    return NULL;
  }
  size_t len = strlen(s);
  char *copy = (char *)malloc(len + 1);
  if (copy != NULL) {
    memcpy(copy, s, len + 1);
  }
  return copy;
}

static char *mbt_sqlite_copy_db_errmsg(void *db) {
  if (db != NULL && s_api.errmsg != NULL) {
    const char *msg = s_api.errmsg(db);
    if (msg != NULL) {
      return mbt_sqlite_dup_cstr(msg);
    }
  }
  return NULL;
}

static char *mbt_sqlite_copy_stmt_errmsg(void *stmt) {
  if (stmt != NULL && s_api.db_handle != NULL) {
    void *db = s_api.db_handle(stmt);
    if (db != NULL) {
      return mbt_sqlite_copy_db_errmsg(db);
    }
  }
  return NULL;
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

/* --- Refcounted Database & Statement inner handles + async dispose ------ */

typedef struct {
  _Atomic int32_t refs;
  _Atomic int32_t has_handle;
  pthread_mutex_t mu;
  void *db;
} mbt_sqlite_db_inner_t;

typedef struct {
  mbt_sqlite_db_inner_t *inner;
} mbt_sqlite_db_t;

typedef struct {
  _Atomic int32_t refs;
  _Atomic int32_t has_handle;
  pthread_mutex_t mu;
  void *stmt;
} mbt_sqlite_stmt_inner_t;

typedef struct {
  mbt_sqlite_stmt_inner_t *inner;
} mbt_sqlite_stmt_t;

static mbt_sqlite_db_inner_t *mbt_sqlite_db_inner_new(void *db) {
  mbt_sqlite_db_inner_t *in =
      (mbt_sqlite_db_inner_t *)calloc(1, sizeof(mbt_sqlite_db_inner_t));
  if (in == NULL) {
    return NULL;
  }
  atomic_init(&in->refs, 1);
  atomic_init(&in->has_handle, db != NULL ? 1 : 0);
  pthread_mutex_init(&in->mu, NULL);
  in->db = db;
  return in;
}

static mbt_sqlite_db_inner_t *mbt_sqlite_db_retain(void *db_h) {
  mbt_sqlite_db_t *h = (mbt_sqlite_db_t *)db_h;
  if (h == NULL || h->inner == NULL) {
    return NULL;
  }
  mbt_sqlite_db_inner_t *in = h->inner;
  atomic_fetch_add_explicit(&in->refs, 1, memory_order_relaxed);
  return in;
}

static void mbt_sqlite_db_inner_release(mbt_sqlite_db_inner_t *in) {
  if (in == NULL) {
    return;
  }
  if (atomic_fetch_sub_explicit(&in->refs, 1, memory_order_acq_rel) != 1) {
    return;
  }
  pthread_mutex_destroy(&in->mu);
  free(in);
}

static mbt_sqlite_stmt_inner_t *mbt_sqlite_stmt_inner_new(void *stmt) {
  mbt_sqlite_stmt_inner_t *in =
      (mbt_sqlite_stmt_inner_t *)calloc(1, sizeof(mbt_sqlite_stmt_inner_t));
  if (in == NULL) {
    return NULL;
  }
  atomic_init(&in->refs, 1);
  atomic_init(&in->has_handle, stmt != NULL ? 1 : 0);
  pthread_mutex_init(&in->mu, NULL);
  in->stmt = stmt;
  return in;
}

static mbt_sqlite_stmt_inner_t *mbt_sqlite_stmt_retain(void *stmt_h) {
  mbt_sqlite_stmt_t *h = (mbt_sqlite_stmt_t *)stmt_h;
  if (h == NULL || h->inner == NULL) {
    return NULL;
  }
  mbt_sqlite_stmt_inner_t *in = h->inner;
  atomic_fetch_add_explicit(&in->refs, 1, memory_order_relaxed);
  return in;
}

static void mbt_sqlite_stmt_inner_release(mbt_sqlite_stmt_inner_t *in) {
  if (in == NULL) {
    return;
  }
  if (atomic_fetch_sub_explicit(&in->refs, 1, memory_order_acq_rel) != 1) {
    return;
  }
  pthread_mutex_destroy(&in->mu);
  free(in);
}

static void mbt_sqlite_close_raw_db(void *db) {
  if (db == NULL) {
    return;
  }
  if (s_api.close_v2 != NULL) {
    (void)s_api.close_v2(db);
  } else if (s_api.close != NULL) {
    (void)s_api.close(db);
  }
}

static void mbt_sqlite_dispose_db_sync(mbt_sqlite_db_inner_t *in) {
  pthread_mutex_lock(&in->mu);
  void *db = in->db;
  in->db = NULL;
  atomic_store_explicit(&in->has_handle, 0, memory_order_release);
  if (db != NULL) {
    mbt_sqlite_close_raw_db(db);
  }
  pthread_mutex_unlock(&in->mu);
  mbt_sqlite_db_inner_release(in);
}

static void mbt_sqlite_dispose_stmt_sync(mbt_sqlite_stmt_inner_t *in) {
  pthread_mutex_lock(&in->mu);
  void *stmt = in->stmt;
  in->stmt = NULL;
  atomic_store_explicit(&in->has_handle, 0, memory_order_release);
  if (stmt != NULL && s_api.finalize != NULL) {
    (void)s_api.finalize(stmt);
  }
  pthread_mutex_unlock(&in->mu);
  mbt_sqlite_stmt_inner_release(in);
}

/* Background dispose worker for GC finalizers (never release GIL or block in
 * finalizer). */
typedef struct mbt_sqlite_dispose_node {
  int is_stmt;
  void *inner;
  struct mbt_sqlite_dispose_node *next;
} mbt_sqlite_dispose_node_t;

static pthread_mutex_t s_sqlite_dispose_mu = PTHREAD_MUTEX_INITIALIZER;
static pthread_cond_t s_sqlite_dispose_cv = PTHREAD_COND_INITIALIZER;
static mbt_sqlite_dispose_node_t *s_sqlite_dispose_head = NULL;
static mbt_sqlite_dispose_node_t *s_sqlite_dispose_tail = NULL;
static pthread_t s_sqlite_dispose_thread;
static int s_sqlite_dispose_started = 0;
static int s_sqlite_dispose_shutdown = 0;

static void *mbt_sqlite_dispose_worker(void *arg) {
  (void)arg;
  for (;;) {
    pthread_mutex_lock(&s_sqlite_dispose_mu);
    while (s_sqlite_dispose_head == NULL && !s_sqlite_dispose_shutdown) {
      pthread_cond_wait(&s_sqlite_dispose_cv, &s_sqlite_dispose_mu);
    }
    mbt_sqlite_dispose_node_t *node = s_sqlite_dispose_head;
    if (node != NULL) {
      s_sqlite_dispose_head = node->next;
      if (s_sqlite_dispose_head == NULL) {
        s_sqlite_dispose_tail = NULL;
      }
    } else if (s_sqlite_dispose_shutdown) {
      pthread_mutex_unlock(&s_sqlite_dispose_mu);
      break;
    }
    pthread_mutex_unlock(&s_sqlite_dispose_mu);

    if (node != NULL) {
      if (node->is_stmt) {
        mbt_sqlite_dispose_stmt_sync((mbt_sqlite_stmt_inner_t *)node->inner);
      } else {
        mbt_sqlite_dispose_db_sync((mbt_sqlite_db_inner_t *)node->inner);
      }
      free(node);
    }
  }
  return NULL;
}

__attribute__((destructor)) static void mbt_sqlite_dispose_fini(void) {
  pthread_mutex_lock(&s_sqlite_dispose_mu);
  s_sqlite_dispose_shutdown = 1;
  int started = s_sqlite_dispose_started;
  s_sqlite_dispose_started = 0;
  pthread_cond_broadcast(&s_sqlite_dispose_cv);
  pthread_mutex_unlock(&s_sqlite_dispose_mu);
  if (started) {
    pthread_join(s_sqlite_dispose_thread, NULL);
  }
}

static void mbt_sqlite_dispose_enqueue(int is_stmt, void *inner) {
  mbt_sqlite_dispose_node_t *node =
      (mbt_sqlite_dispose_node_t *)malloc(sizeof(mbt_sqlite_dispose_node_t));
  pthread_mutex_lock(&s_sqlite_dispose_mu);
  if (s_sqlite_dispose_shutdown || node == NULL) {
    pthread_mutex_unlock(&s_sqlite_dispose_mu);
    free(node);
    if (is_stmt) {
      mbt_sqlite_dispose_stmt_sync((mbt_sqlite_stmt_inner_t *)inner);
    } else {
      mbt_sqlite_dispose_db_sync((mbt_sqlite_db_inner_t *)inner);
    }
    return;
  }
  if (!s_sqlite_dispose_started) {
    if (pthread_create(&s_sqlite_dispose_thread, NULL,
                       mbt_sqlite_dispose_worker, NULL) == 0) {
      s_sqlite_dispose_started = 1;
    } else {
      pthread_mutex_unlock(&s_sqlite_dispose_mu);
      free(node);
      if (is_stmt) {
        mbt_sqlite_dispose_stmt_sync((mbt_sqlite_stmt_inner_t *)inner);
      } else {
        mbt_sqlite_dispose_db_sync((mbt_sqlite_db_inner_t *)inner);
      }
      return;
    }
  }
  node->is_stmt = is_stmt;
  node->inner = inner;
  node->next = NULL;
  if (s_sqlite_dispose_tail != NULL) {
    s_sqlite_dispose_tail->next = node;
  } else {
    s_sqlite_dispose_head = node;
  }
  s_sqlite_dispose_tail = node;
  pthread_cond_signal(&s_sqlite_dispose_cv);
  pthread_mutex_unlock(&s_sqlite_dispose_mu);
}

static void mbt_sqlite_db_finalize(void *p) {
  mbt_sqlite_db_t *h = (mbt_sqlite_db_t *)p;
  if (h == NULL || h->inner == NULL) {
    return;
  }
  mbt_sqlite_db_inner_t *in = h->inner;
  h->inner = NULL;
  if (atomic_load_explicit(&in->has_handle, memory_order_acquire) != 0) {
    /* Hand the handle's reference to the async background dispose worker. */
    mbt_sqlite_dispose_enqueue(0, in);
  } else {
    mbt_sqlite_db_inner_release(in);
  }
}

static void mbt_sqlite_stmt_finalize(void *p) {
  mbt_sqlite_stmt_t *h = (mbt_sqlite_stmt_t *)p;
  if (h == NULL || h->inner == NULL) {
    return;
  }
  mbt_sqlite_stmt_inner_t *in = h->inner;
  h->inner = NULL;
  if (atomic_load_explicit(&in->has_handle, memory_order_acquire) != 0) {
    mbt_sqlite_dispose_enqueue(1, in);
  } else {
    mbt_sqlite_stmt_inner_release(in);
  }
}

MOONBIT_FFI_EXPORT int32_t mbt_sqlite_is_null(void *p) { return p == NULL; }

MOONBIT_FFI_EXPORT void *mbt_sqlite_assume_handle(void *p) { return p; }

__attribute__((noinline)) MOONBIT_FFI_EXPORT void mbt_sqlite_keep_alive(
    void *p) {
  __asm__ __volatile__("" : : "r"(p) : "memory");
}

/* --- Public FFI entrypoints --------------------------------------------- */

MOONBIT_FFI_EXPORT moonbit_string_t mbt_sqlite_version(void) {
  if (!mbt_sqlite_ensure_loaded()) {
    return moonbit_make_string_raw(0);
  }
  const char *ver = s_api.libversion();
  return linux_utf8_to_string_nonnull(ver, 0);
}

static void *mbt_sqlite_open_with_cpath(const char *path, int32_t flags) {
  void *db = NULL;
  int rc = 0;
  char *err_copy = NULL;
  {
    LINUX_GIL_RELEASE_SCOPE;
    rc = s_api.open_v2(path, &db, (int)flags, NULL);
    if (rc != MBT_SQLITE_OK || db == NULL) {
      err_copy = mbt_sqlite_copy_db_errmsg(db);
      if (db != NULL) {
        mbt_sqlite_close_raw_db(db);
        db = NULL;
      }
    }
  }
  if (rc != MBT_SQLITE_OK || db == NULL) {
    mbt_sqlite_stash_err(rc != MBT_SQLITE_OK ? rc : MBT_SQLITE_ERROR, err_copy);
    free(err_copy);
    return NULL;
  }
  free(err_copy);

  mbt_sqlite_db_inner_t *in = mbt_sqlite_db_inner_new(db);
  if (in == NULL) {
    {
      LINUX_GIL_RELEASE_SCOPE;
      mbt_sqlite_close_raw_db(db);
    }
    mbt_sqlite_stash_err(MBT_SQLITE_NOMEM, "out of memory");
    return NULL;
  }
  mbt_sqlite_db_t *h = (mbt_sqlite_db_t *)moonbit_make_external_object(
      mbt_sqlite_db_finalize, sizeof(mbt_sqlite_db_t));
  h->inner = in;
  return h;
}

static void *mbt_sqlite_open_with_flags(moonbit_string_t path, int32_t flags) {
  if (!mbt_sqlite_ensure_loaded()) {
    mbt_sqlite_stash_err(MBT_SQLITE_ERROR, s_api.load_err);
    return NULL;
  }
  LINUX_STR_TMP(u, path);
  if (u == NULL) {
    mbt_sqlite_stash_err(MBT_SQLITE_MISUSE, "invalid database path");
    return NULL;
  }
  return mbt_sqlite_open_with_cpath(u, flags);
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
  return mbt_sqlite_open_with_cpath(
      ":memory:", MBT_SQLITE_OPEN_READWRITE | MBT_SQLITE_OPEN_CREATE);
}

MOONBIT_FFI_EXPORT int32_t mbt_sqlite_close(void *db_h) {
  mbt_sqlite_db_inner_t *in = mbt_sqlite_db_retain(db_h);
  if (in == NULL) {
    return MBT_SQLITE_OK;
  }
  int rc = MBT_SQLITE_OK;
  char *err_copy = NULL;
  {
    /* Fixed lock order: release GIL BEFORE acquiring in->mu. */
    LINUX_GIL_RELEASE_SCOPE;
    pthread_mutex_lock(&in->mu);
    void *db = in->db;
    if (db != NULL) {
      if (s_api.close_v2 != NULL) {
        in->db = NULL;
        atomic_store_explicit(&in->has_handle, 0, memory_order_release);
        rc = s_api.close_v2(db);
      } else {
        rc = s_api.close(db);
        if (rc == MBT_SQLITE_OK) {
          in->db = NULL;
          atomic_store_explicit(&in->has_handle, 0, memory_order_release);
        } else {
          err_copy = mbt_sqlite_copy_db_errmsg(db);
        }
      }
    }
    pthread_mutex_unlock(&in->mu);
  }
  if (rc != MBT_SQLITE_OK) {
    mbt_sqlite_stash_err(rc, err_copy);
  }
  free(err_copy);
  mbt_sqlite_db_inner_release(in);
  return rc;
}

MOONBIT_FFI_EXPORT int32_t mbt_sqlite_exec(void *db_h, moonbit_string_t sql) {
  mbt_sqlite_db_inner_t *in = mbt_sqlite_db_retain(db_h);
  if (in == NULL) {
    mbt_sqlite_stash_err(MBT_SQLITE_MISUSE, "database is closed");
    return MBT_SQLITE_MISUSE;
  }
  LINUX_STR_TMP(u, sql);
  if (u == NULL) {
    mbt_sqlite_db_inner_release(in);
    mbt_sqlite_stash_err(MBT_SQLITE_MISUSE, "invalid SQL string");
    return MBT_SQLITE_MISUSE;
  }
  char *err_copy = NULL;
  int rc = MBT_SQLITE_MISUSE;
  {
    LINUX_GIL_RELEASE_SCOPE;
    pthread_mutex_lock(&in->mu);
    if (in->db == NULL) {
      err_copy = mbt_sqlite_dup_cstr("database is closed");
      rc = MBT_SQLITE_MISUSE;
    } else {
      char *err_msg = NULL;
      rc = s_api.exec(in->db, u, NULL, NULL, &err_msg);
      if (rc != MBT_SQLITE_OK) {
        if (err_msg != NULL) {
          err_copy = mbt_sqlite_dup_cstr(err_msg);
        } else {
          err_copy = mbt_sqlite_copy_db_errmsg(in->db);
        }
      }
      if (err_msg != NULL) {
        s_api.free(err_msg);
      }
    }
    pthread_mutex_unlock(&in->mu);
  }
  if (rc != MBT_SQLITE_OK) {
    mbt_sqlite_stash_err(rc, err_copy);
  }
  free(err_copy);
  mbt_sqlite_db_inner_release(in);
  return rc;
}

MOONBIT_FFI_EXPORT void *mbt_sqlite_prepare(void *db_h, moonbit_string_t sql) {
  mbt_sqlite_db_inner_t *in = mbt_sqlite_db_retain(db_h);
  if (in == NULL) {
    mbt_sqlite_stash_err(MBT_SQLITE_MISUSE, "database is closed");
    return NULL;
  }
  LINUX_STR_TMP(u, sql);
  if (u == NULL) {
    mbt_sqlite_db_inner_release(in);
    mbt_sqlite_stash_err(MBT_SQLITE_MISUSE, "invalid SQL string");
    return NULL;
  }
  size_t len = strlen(u);
  if (len > (size_t)INT_MAX) {
    mbt_sqlite_db_inner_release(in);
    mbt_sqlite_stash_err(MBT_SQLITE_MISUSE, "SQL string too large");
    return NULL;
  }
  void *stmt = NULL;
  char *err_copy = NULL;
  int rc = MBT_SQLITE_MISUSE;
  {
    LINUX_GIL_RELEASE_SCOPE;
    pthread_mutex_lock(&in->mu);
    if (in->db == NULL) {
      err_copy = mbt_sqlite_dup_cstr("database is closed");
      rc = MBT_SQLITE_MISUSE;
    } else {
      rc = s_api.prepare_v2(in->db, u, (int)len, &stmt, NULL);
      if (rc != MBT_SQLITE_OK) {
        err_copy = mbt_sqlite_copy_db_errmsg(in->db);
        if (stmt != NULL) {
          s_api.finalize(stmt);
          stmt = NULL;
        }
      } else if (stmt == NULL) {
        err_copy = mbt_sqlite_dup_cstr("empty or comment-only SQL");
        rc = MBT_SQLITE_MISUSE;
      }
    }
    pthread_mutex_unlock(&in->mu);
  }
  mbt_sqlite_db_inner_release(in);
  if (rc != MBT_SQLITE_OK || stmt == NULL) {
    mbt_sqlite_stash_err(rc, err_copy);
    free(err_copy);
    return NULL;
  }
  free(err_copy);

  mbt_sqlite_stmt_inner_t *sin = mbt_sqlite_stmt_inner_new(stmt);
  if (sin == NULL) {
    {
      LINUX_GIL_RELEASE_SCOPE;
      s_api.finalize(stmt);
    }
    mbt_sqlite_stash_err(MBT_SQLITE_NOMEM, "out of memory");
    return NULL;
  }
  mbt_sqlite_stmt_t *sh = (mbt_sqlite_stmt_t *)moonbit_make_external_object(
      mbt_sqlite_stmt_finalize, sizeof(mbt_sqlite_stmt_t));
  sh->inner = sin;
  return sh;
}

MOONBIT_FFI_EXPORT int32_t mbt_sqlite_changes(void *db_h) {
  if (!mbt_sqlite_ensure_loaded()) {
    return 0;
  }
  mbt_sqlite_db_inner_t *in = mbt_sqlite_db_retain(db_h);
  if (in == NULL) {
    return 0;
  }
  int32_t n = 0;
  {
    LINUX_GIL_RELEASE_SCOPE;
    pthread_mutex_lock(&in->mu);
    if (in->db != NULL) {
      n = (int32_t)s_api.changes(in->db);
    }
    pthread_mutex_unlock(&in->mu);
  }
  mbt_sqlite_db_inner_release(in);
  return n;
}

MOONBIT_FFI_EXPORT int64_t mbt_sqlite_last_insert_rowid(void *db_h) {
  if (!mbt_sqlite_ensure_loaded()) {
    return 0;
  }
  mbt_sqlite_db_inner_t *in = mbt_sqlite_db_retain(db_h);
  if (in == NULL) {
    return 0;
  }
  int64_t rowid = 0;
  {
    LINUX_GIL_RELEASE_SCOPE;
    pthread_mutex_lock(&in->mu);
    if (in->db != NULL) {
      rowid = s_api.last_insert_rowid(in->db);
    }
    pthread_mutex_unlock(&in->mu);
  }
  mbt_sqlite_db_inner_release(in);
  return rowid;
}

MOONBIT_FFI_EXPORT moonbit_string_t mbt_sqlite_errmsg(void *db_h) {
  if (!mbt_sqlite_ensure_loaded()) {
    return linux_utf8_to_string_nonnull("database is closed", 0);
  }
  mbt_sqlite_db_inner_t *in = mbt_sqlite_db_retain(db_h);
  if (in == NULL) {
    return linux_utf8_to_string_nonnull("database is closed", 0);
  }
  char *copy = NULL;
  {
    LINUX_GIL_RELEASE_SCOPE;
    pthread_mutex_lock(&in->mu);
    if (in->db == NULL) {
      copy = mbt_sqlite_dup_cstr("database is closed");
    } else {
      copy = mbt_sqlite_copy_db_errmsg(in->db);
    }
    pthread_mutex_unlock(&in->mu);
  }
  mbt_sqlite_db_inner_release(in);
  moonbit_string_t out =
      linux_utf8_to_string_nonnull(copy != NULL ? copy : "", 0);
  free(copy);
  return out;
}

MOONBIT_FFI_EXPORT int32_t mbt_sqlite_bind_null(void *stmt_h, int32_t idx) {
  mbt_sqlite_stmt_inner_t *in = mbt_sqlite_stmt_retain(stmt_h);
  if (in == NULL) {
    mbt_sqlite_stash_err(MBT_SQLITE_MISUSE, "statement is finalized");
    return MBT_SQLITE_MISUSE;
  }
  int rc = MBT_SQLITE_MISUSE;
  char *err_copy = NULL;
  {
    LINUX_GIL_RELEASE_SCOPE;
    pthread_mutex_lock(&in->mu);
    if (in->stmt == NULL) {
      err_copy = mbt_sqlite_dup_cstr("statement is finalized");
    } else {
      rc = s_api.bind_null(in->stmt, (int)idx);
      if (rc != MBT_SQLITE_OK) {
        err_copy = mbt_sqlite_copy_stmt_errmsg(in->stmt);
      }
    }
    pthread_mutex_unlock(&in->mu);
  }
  if (rc != MBT_SQLITE_OK) {
    mbt_sqlite_stash_err(rc, err_copy);
  }
  free(err_copy);
  mbt_sqlite_stmt_inner_release(in);
  return rc;
}

MOONBIT_FFI_EXPORT int32_t mbt_sqlite_bind_int64(void *stmt_h, int32_t idx,
                                                 int64_t val) {
  mbt_sqlite_stmt_inner_t *in = mbt_sqlite_stmt_retain(stmt_h);
  if (in == NULL) {
    mbt_sqlite_stash_err(MBT_SQLITE_MISUSE, "statement is finalized");
    return MBT_SQLITE_MISUSE;
  }
  int rc = MBT_SQLITE_MISUSE;
  char *err_copy = NULL;
  {
    LINUX_GIL_RELEASE_SCOPE;
    pthread_mutex_lock(&in->mu);
    if (in->stmt == NULL) {
      err_copy = mbt_sqlite_dup_cstr("statement is finalized");
    } else {
      rc = s_api.bind_int64(in->stmt, (int)idx, val);
      if (rc != MBT_SQLITE_OK) {
        err_copy = mbt_sqlite_copy_stmt_errmsg(in->stmt);
      }
    }
    pthread_mutex_unlock(&in->mu);
  }
  if (rc != MBT_SQLITE_OK) {
    mbt_sqlite_stash_err(rc, err_copy);
  }
  free(err_copy);
  mbt_sqlite_stmt_inner_release(in);
  return rc;
}

MOONBIT_FFI_EXPORT int32_t mbt_sqlite_bind_double(void *stmt_h, int32_t idx,
                                                  double val) {
  mbt_sqlite_stmt_inner_t *in = mbt_sqlite_stmt_retain(stmt_h);
  if (in == NULL) {
    mbt_sqlite_stash_err(MBT_SQLITE_MISUSE, "statement is finalized");
    return MBT_SQLITE_MISUSE;
  }
  int rc = MBT_SQLITE_MISUSE;
  char *err_copy = NULL;
  {
    LINUX_GIL_RELEASE_SCOPE;
    pthread_mutex_lock(&in->mu);
    if (in->stmt == NULL) {
      err_copy = mbt_sqlite_dup_cstr("statement is finalized");
    } else {
      rc = s_api.bind_double(in->stmt, (int)idx, val);
      if (rc != MBT_SQLITE_OK) {
        err_copy = mbt_sqlite_copy_stmt_errmsg(in->stmt);
      }
    }
    pthread_mutex_unlock(&in->mu);
  }
  if (rc != MBT_SQLITE_OK) {
    mbt_sqlite_stash_err(rc, err_copy);
  }
  free(err_copy);
  mbt_sqlite_stmt_inner_release(in);
  return rc;
}

MOONBIT_FFI_EXPORT int32_t mbt_sqlite_bind_text(void *stmt_h, int32_t idx,
                                                moonbit_string_t val) {
  mbt_sqlite_stmt_inner_t *in = mbt_sqlite_stmt_retain(stmt_h);
  if (in == NULL) {
    mbt_sqlite_stash_err(MBT_SQLITE_MISUSE, "statement is finalized");
    return MBT_SQLITE_MISUSE;
  }
  LINUX_STR_TMP(u, val);
  if (u == NULL) {
    mbt_sqlite_stmt_inner_release(in);
    mbt_sqlite_stash_err(MBT_SQLITE_MISUSE, "invalid text value");
    return MBT_SQLITE_MISUSE;
  }
  size_t len = strlen(u);
  if (len > (size_t)INT_MAX) {
    mbt_sqlite_stmt_inner_release(in);
    mbt_sqlite_stash_err(MBT_SQLITE_MISUSE, "text value too large");
    return MBT_SQLITE_MISUSE;
  }
  int rc = MBT_SQLITE_MISUSE;
  char *err_copy = NULL;
  {
    LINUX_GIL_RELEASE_SCOPE;
    pthread_mutex_lock(&in->mu);
    if (in->stmt == NULL) {
      err_copy = mbt_sqlite_dup_cstr("statement is finalized");
    } else {
      rc = s_api.bind_text(in->stmt, (int)idx, u, (int)len,
                           MBT_SQLITE_TRANSIENT);
      if (rc != MBT_SQLITE_OK) {
        err_copy = mbt_sqlite_copy_stmt_errmsg(in->stmt);
      }
    }
    pthread_mutex_unlock(&in->mu);
  }
  if (rc != MBT_SQLITE_OK) {
    mbt_sqlite_stash_err(rc, err_copy);
  }
  free(err_copy);
  mbt_sqlite_stmt_inner_release(in);
  return rc;
}

MOONBIT_FFI_EXPORT int32_t mbt_sqlite_bind_blob(void *stmt_h, int32_t idx,
                                                moonbit_bytes_t val) {
  mbt_sqlite_stmt_inner_t *in = mbt_sqlite_stmt_retain(stmt_h);
  if (in == NULL) {
    mbt_sqlite_stash_err(MBT_SQLITE_MISUSE, "statement is finalized");
    return MBT_SQLITE_MISUSE;
  }
  const void *ptr = linux_bytes_ptr(val);
  size_t len = linux_bytes_len(val);
  if (len > (size_t)INT_MAX) {
    mbt_sqlite_stmt_inner_release(in);
    mbt_sqlite_stash_err(MBT_SQLITE_MISUSE, "blob value too large");
    return MBT_SQLITE_MISUSE;
  }
  static const uint8_t empty_blob = 0;
  const void *nonnull_ptr = (ptr != NULL && len > 0) ? ptr : &empty_blob;
  int rc = MBT_SQLITE_MISUSE;
  char *err_copy = NULL;
  {
    LINUX_GIL_RELEASE_SCOPE;
    pthread_mutex_lock(&in->mu);
    if (in->stmt == NULL) {
      err_copy = mbt_sqlite_dup_cstr("statement is finalized");
    } else {
      rc = s_api.bind_blob(in->stmt, (int)idx, nonnull_ptr, (int)len,
                           MBT_SQLITE_TRANSIENT);
      if (rc != MBT_SQLITE_OK) {
        err_copy = mbt_sqlite_copy_stmt_errmsg(in->stmt);
      }
    }
    pthread_mutex_unlock(&in->mu);
  }
  if (rc != MBT_SQLITE_OK) {
    mbt_sqlite_stash_err(rc, err_copy);
  }
  free(err_copy);
  mbt_sqlite_stmt_inner_release(in);
  return rc;
}

MOONBIT_FFI_EXPORT int32_t mbt_sqlite_step(void *stmt_h) {
  mbt_sqlite_stmt_inner_t *in = mbt_sqlite_stmt_retain(stmt_h);
  if (in == NULL) {
    mbt_sqlite_stash_err(MBT_SQLITE_MISUSE, "statement is finalized");
    return MBT_SQLITE_MISUSE;
  }
  int rc = MBT_SQLITE_MISUSE;
  char *err_copy = NULL;
  {
    LINUX_GIL_RELEASE_SCOPE;
    pthread_mutex_lock(&in->mu);
    if (in->stmt == NULL) {
      err_copy = mbt_sqlite_dup_cstr("statement is finalized");
    } else {
      rc = s_api.step(in->stmt);
      if (rc != MBT_SQLITE_ROW && rc != MBT_SQLITE_DONE) {
        err_copy = mbt_sqlite_copy_stmt_errmsg(in->stmt);
      }
    }
    pthread_mutex_unlock(&in->mu);
  }
  if (rc != MBT_SQLITE_ROW && rc != MBT_SQLITE_DONE) {
    mbt_sqlite_stash_err(rc, err_copy);
  }
  free(err_copy);
  mbt_sqlite_stmt_inner_release(in);
  return rc;
}

MOONBIT_FFI_EXPORT int32_t mbt_sqlite_reset(void *stmt_h) {
  mbt_sqlite_stmt_inner_t *in = mbt_sqlite_stmt_retain(stmt_h);
  if (in == NULL) {
    mbt_sqlite_stash_err(MBT_SQLITE_MISUSE, "statement is finalized");
    return MBT_SQLITE_MISUSE;
  }
  int rc = MBT_SQLITE_MISUSE;
  char *err_copy = NULL;
  {
    LINUX_GIL_RELEASE_SCOPE;
    pthread_mutex_lock(&in->mu);
    if (in->stmt == NULL) {
      err_copy = mbt_sqlite_dup_cstr("statement is finalized");
    } else {
      rc = s_api.reset(in->stmt);
      if (rc != MBT_SQLITE_OK) {
        err_copy = mbt_sqlite_copy_stmt_errmsg(in->stmt);
      }
    }
    pthread_mutex_unlock(&in->mu);
  }
  if (rc != MBT_SQLITE_OK) {
    mbt_sqlite_stash_err(rc, err_copy);
  }
  free(err_copy);
  mbt_sqlite_stmt_inner_release(in);
  return rc;
}

MOONBIT_FFI_EXPORT int32_t mbt_sqlite_finalize(void *stmt_h) {
  mbt_sqlite_stmt_inner_t *in = mbt_sqlite_stmt_retain(stmt_h);
  if (in == NULL) {
    return MBT_SQLITE_OK;
  }
  int rc = MBT_SQLITE_OK;
  {
    LINUX_GIL_RELEASE_SCOPE;
    pthread_mutex_lock(&in->mu);
    void *stmt = in->stmt;
    /* sqlite3_finalize always destroys the prepared statement even on error. */
    in->stmt = NULL;
    atomic_store_explicit(&in->has_handle, 0, memory_order_release);
    if (stmt != NULL) {
      rc = s_api.finalize(stmt);
    }
    pthread_mutex_unlock(&in->mu);
  }
  if (rc != MBT_SQLITE_OK) {
    mbt_sqlite_stash_err(rc, NULL);
  }
  mbt_sqlite_stmt_inner_release(in);
  return rc;
}

MOONBIT_FFI_EXPORT int32_t mbt_sqlite_column_count(void *stmt_h) {
  mbt_sqlite_stmt_inner_t *in = mbt_sqlite_stmt_retain(stmt_h);
  if (in == NULL) {
    return 0;
  }
  int32_t n = 0;
  {
    LINUX_GIL_RELEASE_SCOPE;
    pthread_mutex_lock(&in->mu);
    if (in->stmt != NULL) {
      n = (int32_t)s_api.column_count(in->stmt);
    }
    pthread_mutex_unlock(&in->mu);
  }
  mbt_sqlite_stmt_inner_release(in);
  return n;
}

MOONBIT_FFI_EXPORT moonbit_string_t mbt_sqlite_column_name(void *stmt_h,
                                                           int32_t col) {
  mbt_sqlite_stmt_inner_t *in = mbt_sqlite_stmt_retain(stmt_h);
  if (in == NULL) {
    return moonbit_make_string_raw(0);
  }
  char *copy = NULL;
  {
    LINUX_GIL_RELEASE_SCOPE;
    pthread_mutex_lock(&in->mu);
    if (in->stmt != NULL) {
      copy = mbt_sqlite_dup_cstr(s_api.column_name(in->stmt, (int)col));
    }
    pthread_mutex_unlock(&in->mu);
  }
  mbt_sqlite_stmt_inner_release(in);
  moonbit_string_t out = copy != NULL ? linux_utf8_to_string_nonnull(copy, 0)
                                      : moonbit_make_string_raw(0);
  free(copy);
  return out;
}

MOONBIT_FFI_EXPORT int32_t mbt_sqlite_column_type(void *stmt_h, int32_t col) {
  mbt_sqlite_stmt_inner_t *in = mbt_sqlite_stmt_retain(stmt_h);
  if (in == NULL) {
    return 5; /* SQLITE_NULL */
  }
  int32_t t = 5;
  {
    LINUX_GIL_RELEASE_SCOPE;
    pthread_mutex_lock(&in->mu);
    if (in->stmt != NULL) {
      t = (int32_t)s_api.column_type(in->stmt, (int)col);
    }
    pthread_mutex_unlock(&in->mu);
  }
  mbt_sqlite_stmt_inner_release(in);
  return t;
}

MOONBIT_FFI_EXPORT int64_t mbt_sqlite_column_int64(void *stmt_h, int32_t col) {
  mbt_sqlite_stmt_inner_t *in = mbt_sqlite_stmt_retain(stmt_h);
  if (in == NULL) {
    return 0;
  }
  int64_t v = 0;
  {
    LINUX_GIL_RELEASE_SCOPE;
    pthread_mutex_lock(&in->mu);
    if (in->stmt != NULL) {
      v = s_api.column_int64(in->stmt, (int)col);
    }
    pthread_mutex_unlock(&in->mu);
  }
  mbt_sqlite_stmt_inner_release(in);
  return v;
}

MOONBIT_FFI_EXPORT double mbt_sqlite_column_double(void *stmt_h, int32_t col) {
  mbt_sqlite_stmt_inner_t *in = mbt_sqlite_stmt_retain(stmt_h);
  if (in == NULL) {
    return 0.0;
  }
  double v = 0.0;
  {
    LINUX_GIL_RELEASE_SCOPE;
    pthread_mutex_lock(&in->mu);
    if (in->stmt != NULL) {
      v = s_api.column_double(in->stmt, (int)col);
    }
    pthread_mutex_unlock(&in->mu);
  }
  mbt_sqlite_stmt_inner_release(in);
  return v;
}

MOONBIT_FFI_EXPORT moonbit_string_t mbt_sqlite_column_text(void *stmt_h,
                                                           int32_t col) {
  mbt_sqlite_stmt_inner_t *in = mbt_sqlite_stmt_retain(stmt_h);
  if (in == NULL) {
    return moonbit_make_string_raw(0);
  }
  char stack_buf[256];
  char *heap_buf = NULL;
  const char *src = NULL;
  {
    LINUX_GIL_RELEASE_SCOPE;
    pthread_mutex_lock(&in->mu);
    if (in->stmt != NULL) {
      const unsigned char *txt = s_api.column_text(in->stmt, (int)col);
      if (txt != NULL) {
        size_t len = strlen((const char *)txt);
        if (len + 1 <= sizeof(stack_buf)) {
          memcpy(stack_buf, txt, len + 1);
          src = stack_buf;
        } else {
          heap_buf = (char *)malloc(len + 1);
          if (heap_buf != NULL) {
            memcpy(heap_buf, txt, len + 1);
            src = heap_buf;
          }
        }
      }
    }
    pthread_mutex_unlock(&in->mu);
  }
  mbt_sqlite_stmt_inner_release(in);
  moonbit_string_t out = src != NULL ? linux_utf8_to_string_nonnull(src, 0)
                                     : moonbit_make_string_raw(0);
  free(heap_buf);
  return out;
}

MOONBIT_FFI_EXPORT moonbit_bytes_t mbt_sqlite_column_blob(void *stmt_h,
                                                          int32_t col) {
  mbt_sqlite_stmt_inner_t *in = mbt_sqlite_stmt_retain(stmt_h);
  if (in == NULL) {
    return moonbit_make_bytes_raw(0);
  }
  uint8_t stack_buf[256];
  uint8_t *heap_buf = NULL;
  const uint8_t *src = NULL;
  int32_t len = 0;
  {
    LINUX_GIL_RELEASE_SCOPE;
    pthread_mutex_lock(&in->mu);
    if (in->stmt != NULL) {
      const void *ptr = s_api.column_blob(in->stmt, (int)col);
      int n = s_api.column_bytes(in->stmt, (int)col);
      if (ptr != NULL && n > 0) {
        len = (int32_t)n;
        if ((size_t)n <= sizeof(stack_buf)) {
          memcpy(stack_buf, ptr, (size_t)n);
          src = stack_buf;
        } else {
          heap_buf = (uint8_t *)malloc((size_t)n);
          if (heap_buf != NULL) {
            memcpy(heap_buf, ptr, (size_t)n);
            src = heap_buf;
          } else {
            len = 0;
          }
        }
      }
    }
    pthread_mutex_unlock(&in->mu);
  }
  mbt_sqlite_stmt_inner_release(in);
  if (src == NULL || len <= 0) {
    free(heap_buf);
    return moonbit_make_bytes_raw(0);
  }
  moonbit_bytes_t out = moonbit_make_bytes_raw(len);
  memcpy(out, src, (size_t)len);
  free(heap_buf);
  return out;
}

/* --- Internal concurrency stress test helpers (sqlite3_wbtest.mbt) ------ */

typedef struct {
  mbt_sqlite_db_inner_t *in;
  int32_t iters;
} mbt_sqlite_test_db_arg_t;

static void *mbt_sqlite_test_db_exec_worker(void *arg) {
  mbt_sqlite_test_db_arg_t *a = (mbt_sqlite_test_db_arg_t *)arg;
  for (int32_t i = 0; i < a->iters; i++) {
    pthread_mutex_lock(&a->in->mu);
    if (a->in->db != NULL) {
      char *err_msg = NULL;
      (void)s_api.exec(a->in->db, "SELECT 1;", NULL, NULL, &err_msg);
      if (err_msg != NULL) {
        s_api.free(err_msg);
      }
      (void)s_api.changes(a->in->db);
    }
    pthread_mutex_unlock(&a->in->mu);
  }
  mbt_sqlite_db_inner_release(a->in);
  return NULL;
}

static void *mbt_sqlite_test_db_close_worker(void *arg) {
  mbt_sqlite_db_inner_t *in = (mbt_sqlite_db_inner_t *)arg;
  mbt_sqlite_dispose_db_sync(in);
  return NULL;
}

MOONBIT_FFI_EXPORT int32_t mbt_sqlite_test_concurrent_db_close(void *db_h,
                                                               int32_t iters) {
  mbt_sqlite_db_inner_t *in1 = mbt_sqlite_db_retain(db_h);
  mbt_sqlite_db_inner_t *in2 = mbt_sqlite_db_retain(db_h);
  if (in1 == NULL || in2 == NULL) {
    mbt_sqlite_db_inner_release(in1);
    mbt_sqlite_db_inner_release(in2);
    return -1;
  }
  mbt_sqlite_test_db_arg_t arg = {in1, iters > 0 ? iters : 50};
  pthread_t t_exec, t_close;
  int s1 = pthread_create(&t_exec, NULL, mbt_sqlite_test_db_exec_worker, &arg);
  if (s1 != 0) {
    mbt_sqlite_db_inner_release(in1);
    mbt_sqlite_db_inner_release(in2);
    return -1;
  }
  int s2 = pthread_create(&t_close, NULL, mbt_sqlite_test_db_close_worker, in2);
  if (s2 != 0) {
    mbt_sqlite_db_inner_release(in2);
  }
  {
    LINUX_GIL_RELEASE_SCOPE;
    pthread_join(t_exec, NULL);
    if (s2 == 0) {
      pthread_join(t_close, NULL);
    }
  }
  return s2 == 0 ? 0 : -1;
}

typedef struct {
  mbt_sqlite_stmt_inner_t *in;
  int32_t iters;
} mbt_sqlite_test_stmt_arg_t;

static void *mbt_sqlite_test_stmt_step_worker(void *arg) {
  mbt_sqlite_test_stmt_arg_t *a = (mbt_sqlite_test_stmt_arg_t *)arg;
  for (int32_t i = 0; i < a->iters; i++) {
    pthread_mutex_lock(&a->in->mu);
    if (a->in->stmt != NULL) {
      int rc = s_api.step(a->in->stmt);
      if (rc == MBT_SQLITE_ROW) {
        (void)s_api.column_count(a->in->stmt);
      }
      (void)s_api.reset(a->in->stmt);
    }
    pthread_mutex_unlock(&a->in->mu);
  }
  mbt_sqlite_stmt_inner_release(a->in);
  return NULL;
}

static void *mbt_sqlite_test_stmt_fin_worker(void *arg) {
  mbt_sqlite_stmt_inner_t *in = (mbt_sqlite_stmt_inner_t *)arg;
  mbt_sqlite_dispose_stmt_sync(in);
  return NULL;
}

MOONBIT_FFI_EXPORT int32_t
mbt_sqlite_test_concurrent_stmt_finalize(void *stmt_h, int32_t iters) {
  mbt_sqlite_stmt_inner_t *in1 = mbt_sqlite_stmt_retain(stmt_h);
  mbt_sqlite_stmt_inner_t *in2 = mbt_sqlite_stmt_retain(stmt_h);
  if (in1 == NULL || in2 == NULL) {
    mbt_sqlite_stmt_inner_release(in1);
    mbt_sqlite_stmt_inner_release(in2);
    return -1;
  }
  mbt_sqlite_test_stmt_arg_t arg = {in1, iters > 0 ? iters : 50};
  pthread_t t_step, t_fin;
  int s1 =
      pthread_create(&t_step, NULL, mbt_sqlite_test_stmt_step_worker, &arg);
  if (s1 != 0) {
    mbt_sqlite_stmt_inner_release(in1);
    mbt_sqlite_stmt_inner_release(in2);
    return -1;
  }
  int s2 = pthread_create(&t_fin, NULL, mbt_sqlite_test_stmt_fin_worker, in2);
  if (s2 != 0) {
    mbt_sqlite_stmt_inner_release(in2);
  }
  {
    LINUX_GIL_RELEASE_SCOPE;
    pthread_join(t_step, NULL);
    if (s2 == 0) {
      pthread_join(t_fin, NULL);
    }
  }
  return s2 == 0 ? 0 : -1;
}
