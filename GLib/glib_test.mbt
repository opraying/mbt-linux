///|
test "glib: version, program name, path utilities, format_size" {
  assert_true(@GLib.MAJOR_VERSION >= 2)
  assert_true(@GLib.MINOR_VERSION >= 0)
  let _ = @GLib.MICRO_VERSION
  assert_true(@GLib.path_is_absolute("/usr/bin"))
  assert_true(!@GLib.path_is_absolute("relative/path"))
  assert_eq(@GLib.path_get_basename("/tmp/hello.txt"), "hello.txt")
  assert_eq(@GLib.path_get_dirname("/tmp/hello.txt"), "/tmp")
  let sz = @GLib.format_size(1024UL * 1024UL)
  assert_true(!sz.is_empty())
  let old = @GLib.get_prgname()
  @GLib.set_prgname("mbt-glib-test")
  assert_eq(@GLib.get_prgname(), Some("mbt-glib-test"))
  match old {
    Some(p) => @GLib.set_prgname(p)
    None => ()
  }
}

///|
test "glib: DateTime and TimeZone" {
  let tz = @GLib.TimeZone::new_utc()
  assert_eq(tz.identifier(), "UTC")
  let dt = @GLib.DateTime::new_from_iso8601(
    "2026-11-21T12:30:45Z",
    default_tz=tz,
  ).unwrap()
  assert_eq(dt.year(), 2026)
  assert_eq(dt.month(), 11)
  assert_eq(dt.day_of_month(), 21)
  assert_eq(dt.hour(), 12)
  assert_eq(dt.minute(), 30)
  assert_eq(dt.format_iso8601(), Some("2026-11-21T12:30:45Z"))
  let dt2 = dt.add_days(2).unwrap()
  assert_eq(dt2.day_of_month(), 23)
}

///|
test "glib: KeyFile success and GError raise on invalid data" {
  let kf = @GLib.KeyFile::new()
  let data = "[app]\nname=MoonBit\ncount=42\nflag=true\n"
  assert_true(kf.load_from_data(data, data.length().to_uint64()))
  assert_true(kf.has_group("app"))
  assert_eq(kf.get_string("app", "name"), "MoonBit")
  assert_eq(kf.get_integer("app", "count"), 42)
  assert_true(kf.get_boolean("app", "flag"))

  let bad = @GLib.KeyFile::new()
  let err : @LinuxRuntime.GError? = try {
    let _ = bad.load_from_data("not valid ini", 13UL)
    None
  } catch {
    e => Some(e)
  }
  match err {
    Some(e) => {
      assert_true(!e.domain().is_empty())
      assert_true(!e.message().is_empty())
    }
    None => abort("expected KeyFile::load_from_data to raise GError")
  }
}

///|
test "glib: Regex matching and MainLoop quit via timeout" {
  assert_true(@GLib.Regex::match_simple("[0-9]+", "abc123def"))
  assert_true(!@GLib.Regex::match_simple("[0-9]+", "abcdef"))
  let rx = @GLib.Regex::new("[0-9]+")
  assert_eq(rx.pattern(), "[0-9]+")
  let replaced = rx.replace("a12b", 4L, 0, "X")
  assert_eq(replaced, "aXb")

  let ml = @GLib.MainLoop::new(None, false)
  let ran : Ref[Bool] = { val: false, }
  let _ = @LinuxRuntime.timeout_add_once(5U, fn() {
    ran.val = true
    ml.quit()
  })
  ml.run()
  assert_true(ran.val)
  assert_true(!ml.is_running())
}

///|
test "glib: leak check for boxed handles" {
  let before = @LinuxRuntime.live_boxed()
  fn scope() -> Unit raise {
    let tz = @GLib.TimeZone::new_utc()
    let dt = @GLib.DateTime::new_now(tz).unwrap()
    assert_true(dt.year() >= 2020)
  }
  scope()
  assert_eq(@LinuxRuntime.live_boxed(), before)
}

///|
test "glib: GBytes, Variant, Regex::split, KeyFile::load_from_string, GError::matches" {
  let before = @LinuxRuntime.live_boxed()
  fn scope() -> Unit raise {
    // GBytes <-> Bytes round trip
    let raw : Bytes = b"hello\x00world\xff"
    let gb = @GLib.GBytes::from_bytes(raw)
    assert_eq(gb.size(), raw.length().to_uint64())
    assert_eq(gb.to_bytes(), raw)

    // Variant helpers (using g_variant_ref_sink so 0 leaks)
    let vs = @GLib.Variant::from_string("MoonBit 你好")
    assert_eq(vs.as_string(), Some("MoonBit 你好"))
    assert_eq(vs.as_int32(), None)
    let vi = @GLib.Variant::from_int32(42)
    assert_eq(vi.as_int32(), Some(42))
    assert_eq(vi.as_string(), None)
    let vi64 = @GLib.Variant::from_int64(9000000000L)
    assert_eq(vi64.as_int64(), Some(9000000000L))
    let vb = @GLib.Variant::from_bool(true)
    assert_eq(vb.as_bool(), Some(true))
    let vd = @GLib.Variant::from_double(3.5)
    assert_eq(vd.as_double(), Some(3.5))

    // Array[String] (GStrv) via Regex::split
    let rx = @GLib.Regex::new("[,;]+")
    assert_eq(rx.split("alpha,beta;gamma"), ["alpha", "beta", "gamma"])

    // KeyFile::load_from_string + GError::matches
    let kf = @GLib.KeyFile::new()
    kf.load_from_string("[ui]\ntitle=你好 MoonBit 🚀\n")
    assert_eq(kf.get_string("ui", "title"), "你好 MoonBit 🚀")
    let err : @LinuxRuntime.GError? = try {
      let _ = kf.get_string("missing", "k")
      None
    } catch {
      e => Some(e)
    }
    match err {
      Some(e) => assert_true(e.matches(e.domain(), e.code()))
      None => abort("expected missing group GError")
    }
  }
  scope()
  assert_eq(@LinuxRuntime.live_boxed(), before)
}

///|
test "glib: Variant containers (strv, a{sv} dict, tuple, print) and Regex::replace_eval" {
  let before = @LinuxRuntime.live_boxed()
  fn scope() -> Unit raise {
    // 1. Variant strv ("as")
    let vs = @GLib.Variant::from_strv(["alpha", "你好", "🚀"])
    assert_eq(vs.as_strv(), Some(["alpha", "你好", "🚀"]))
    assert_eq(vs.as_string(), None)

    // 2. Variant a{sv} dictionary
    let dict = @GLib.Variant::from_dict([
      ("title", @GLib.Variant::from_string("MoonBit GTK 4")),
      ("count", @GLib.Variant::from_int32(42)),
      ("enabled", @GLib.Variant::from_bool(true)),
      ("ratio", @GLib.Variant::from_double(0.75)),
    ])
    let m = dict.as_dict().unwrap()
    assert_eq(m.length(), 4)
    assert_eq(m.get("title").unwrap().as_string(), Some("MoonBit GTK 4"))
    assert_eq(m.get("count").unwrap().as_int32(), Some(42))
    assert_eq(m.get("enabled").unwrap().as_bool(), Some(true))
    assert_eq(m.get("ratio").unwrap().as_double(), Some(0.75))

    // 3. Variant tuple & print_text
    let tup = @GLib.Variant::from_tuple([
      @GLib.Variant::from_string("ping"),
      @GLib.Variant::from_int32(7),
    ])
    assert_eq(tup.n_children(), 2UL)
    assert_eq(tup.print_text(), "('ping', 7)")

    // 4. Regex::replace_eval (scope="call" callback) + MatchInfo::fetch_pos (2-out tuple)
    let rx = @GLib.Regex::new("[0-9]+")
    let mut hits = 0
    let mut first_pos : (Int32, Int32)? = None
    let replaced = rx.replace_eval(
      "a12b34",
      6L,
      0,
      @GLib.RegexMatchFlags::default(),
      fn(mi, _gs) {
        if hits == 0 {
          first_pos = mi.fetch_pos(0)
        }
        hits += 1
        false
      },
    )
    assert_eq(hits, 2)
    assert_eq(first_pos, Some((1, 3)))
    assert_eq(replaced, "ab")
  }
  scope()
  assert_eq(@LinuxRuntime.live_boxed(), before)
}

///|
fn glib_test_gbytes_roundtrip(src : &@GLib.ToBytes) -> Bytes {
  src.to_gbytes().to_bytes()
}

///|
fn glib_test_to_bytes(src : &@GLib.ToBytes) -> Bytes {
  src.to_bytes()
}

///|
test "glib: ToVariant (dict_of, tuple_of) and ToBytes, 0 leaks" {
  let before = @LinuxRuntime.live_boxed()
  fn scope() -> Unit raise {
    let dict = @GLib.Variant::dict_of([
      ("s", ("k" : String)),
      ("i", (42 : Int32)),
      ("b", (true : Bool)),
      ("d", (1.5 : Double)),
      ("arr", (["a", "b"] : Array[String])),
    ])
    assert_eq(dict.type_string(), "a{sv}")
    let m = dict.as_dict().unwrap()
    assert_eq(m.length(), 5)
    assert_eq(m.get("s").unwrap().as_string(), Some("k"))
    assert_eq(m.get("i").unwrap().as_int32(), Some(42))
    assert_eq(m.get("b").unwrap().as_bool(), Some(true))
    assert_eq(m.get("d").unwrap().as_double(), Some(1.5))
    assert_eq(m.get("arr").unwrap().as_strv(), Some(["a", "b"]))

    let tup = @GLib.Variant::tuple_of([
      ("hello" : String),
      (7 : Int32),
      (99L : Int64),
      (12U : UInt32),
      (34UL : UInt64),
      (false : Bool),
      @GLib.Variant::new_string("raw"),
    ])
    assert_eq(tup.type_string(), "(sixutbs)")
    assert_eq(tup.n_children(), 7UL)
    assert_eq(tup.get_child_value(0UL).as_string(), Some("hello"))
    assert_eq(tup.get_child_value(1UL).as_int32(), Some(7))
    assert_eq(tup.get_child_value(2UL).as_int64(), Some(99L))
    assert_eq(tup.get_child_value(3UL).uint32(), 12U)
    assert_eq(tup.get_child_value(4UL).uint64(), 34UL)
    assert_eq(tup.get_child_value(5UL).as_bool(), Some(false))
    assert_eq(tup.get_child_value(6UL).as_string(), Some("raw"))

    let unit_tup = @GLib.Variant::tuple_of([])
    assert_eq(unit_tup.type_string(), "()")

    assert_eq(
      glib_test_gbytes_roundtrip(("MoonBit 你好" : String)),
      @LinuxRuntime.utf8_bytes("MoonBit 你好"),
    )
    assert_eq(
      glib_test_gbytes_roundtrip((b"\x01\x02\xff" : Bytes)),
      b"\x01\x02\xff",
    )
    let gb = @GLib.GBytes::from_bytes(b"direct")
    assert_eq(glib_test_gbytes_roundtrip(gb), b"direct")
    let raw_slice : Bytes = b"\x00\x11\x22\x33\x44"
    let bv_slice : BytesView = raw_slice[1:4]
    assert_eq(glib_test_gbytes_roundtrip(bv_slice), b"\x11\x22\x33")

    // ToBytes::to_bytes directly without intermediate GBytes roundtrip
    assert_eq(
      glib_test_to_bytes(("MoonBit 你好" : String)),
      @LinuxRuntime.utf8_bytes("MoonBit 你好"),
    )
    assert_eq(glib_test_to_bytes((b"\x01\x02\xff" : Bytes)), b"\x01\x02\xff")
    assert_eq(glib_test_to_bytes(gb), b"direct")
    assert_eq(glib_test_to_bytes(bv_slice), b"\x11\x22\x33")

    // ToVariant for BytesView with non-zero slice offset
    let bv_var = @GLib.ToVariant::to_variant(bv_slice)
    assert_eq(bv_var.as_bytes(), Some(b"\x11\x22\x33"))

    // LNX-10 Variant ay/o/h/u/t/tuple/a{sa{sv}} + KeyFile::groups
    let vb = @GLib.Variant::from_bytes(b"\xde\xad\xbe\xef")
    assert_eq(vb.as_bytes(), Some(b"\xde\xad\xbe\xef"))
    let vo = @GLib.Variant::from_object_path("/org/opraying/Test")
    assert_eq(vo.as_object_path(), Some("/org/opraying/Test"))
    let vh = @GLib.Variant::from_handle(3)
    assert_eq(vh.as_handle(), Some(3))
    assert_eq(@GLib.Variant::from_uint32(77U).as_uint32(), Some(77U))
    assert_eq(@GLib.Variant::from_uint64(88UL).as_uint64(), Some(88UL))

    let tup2 = @GLib.Variant::tuple_of([("k" : String), (b"\x01\x02" : Bytes)])
    let items = tup2.as_tuple().unwrap()
    assert_eq(items.length(), 2)
    assert_eq(items[1].as_bytes(), Some(b"\x01\x02"))

    let nested = @GLib.Variant::from_nested_dict([
      (
        "/obj/1",
        [
          (
            "iface.A",
            @GLib.Variant::from_dict([("count", @GLib.Variant::from_int32(5))]),
          ),
        ],
      ),
    ])
    let m = nested.as_nested_dict().unwrap()
    assert_true(m.contains("/obj/1"))
  }
  scope()
  assert_eq(@LinuxRuntime.live_boxed(), before)
}

///|
fn bytes_to_hex(bs : Bytes) -> String {
  let hex = "0123456789abcdef"
  let sb = StringBuilder()
  for b in bs {
    let v = b.to_int()
    sb.write_char(hex[(v >> 4) & 0xf].to_int().unsafe_to_char())
    sb.write_char(hex[v & 0xf].to_int().unsafe_to_char())
  }
  sb.to_string()
}

///|
test "glib: sha256, sha512, hmac_sha256, random_bytes, user_locale" {
  // NIST FIPS 180-4 SHA-1 vectors
  assert_eq(
    bytes_to_hex(@GLib.sha1(b"")),
    "da39a3ee5e6b4b0d3255bfef95601890afd80709",
  )
  assert_eq(
    bytes_to_hex(@GLib.sha1(b"abc")),
    "a9993e364706816aba3e25717850c26c9cd0d89d",
  )

  // NIST FIPS 180-4 SHA-256 vectors
  assert_eq(
    bytes_to_hex(@GLib.sha256(b"")),
    "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855",
  )
  assert_eq(
    bytes_to_hex(@GLib.sha256(b"abc")),
    "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad",
  )

  // NIST FIPS 180-4 SHA-384 vectors
  assert_eq(
    bytes_to_hex(@GLib.sha384(b"")),
    "38b060a751ac96384cd9327eb1b1e36a21fdb71114be07434c0cc7bf63f6e1da274edebfe76f65fbd51ad2f14898b95b",
  )
  assert_eq(
    bytes_to_hex(@GLib.sha384(b"abc")),
    "cb00753f45a35e8bb5a03d699ac65007272c32ab0eded1631a8b605a43ff5bed8086072ba1e7cc2358baeca134c825a7",
  )

  // NIST FIPS 180-4 SHA-512 vectors
  assert_eq(
    bytes_to_hex(@GLib.sha512(b"")),
    "cf83e1357eefb8bdf1542850d66d8007d620e4050b5715dc83f4a921d36ce9ce47d0d13c5d85f2b0ff8318d2877eec2f63b931bd47417a81a538327af927da3e",
  )
  assert_eq(
    bytes_to_hex(@GLib.sha512(b"abc")),
    "ddaf35a193617abacc417349ae20413112e6fa4e89a97ea20a9eeee64b55d39a2192992a274fc1a836ba3c23a3feebbd454d4423643ce80e2a9ac94fa54ca49f",
  )

  // RFC 2202 HMAC-SHA1 vectors (Test Case 1 & Test Case 2)
  assert_eq(
    bytes_to_hex(@GLib.hmac_sha1(Bytes::make(20, b'\x0b'), b"Hi There")),
    "b617318655057264e28bc0b6fb378c8ef146be00",
  )
  assert_eq(
    bytes_to_hex(@GLib.hmac_sha1(b"Jefe", b"what do ya want for nothing?")),
    "effcdf6ae5eb2fa2d27416d5f184df9c259a7c79",
  )

  // RFC 4231 HMAC-SHA256 vectors (Test Case 1 & Test Case 2) and empty key/data
  assert_eq(
    bytes_to_hex(@GLib.hmac_sha256(Bytes::make(20, b'\x0b'), b"Hi There")),
    "b0344c61d8db38535ca8afceaf0bf12b881dc200c9833da726e9376c2e32cff7",
  )
  assert_eq(
    bytes_to_hex(@GLib.hmac_sha256(b"Jefe", b"what do ya want for nothing?")),
    "5bdcc146bf60754e6a042426089575c75a003f089d2739839dec58b964ec3843",
  )
  assert_eq(
    bytes_to_hex(@GLib.hmac_sha256(b"", b"")),
    "b613679a0814d9ec772f95d778c35fc5ff1697c493715653c6c712144292c5ad",
  )

  // RFC 4231 HMAC-SHA384 vectors (Test Case 1 & Test Case 2)
  assert_eq(
    bytes_to_hex(@GLib.hmac_sha384(Bytes::make(20, b'\x0b'), b"Hi There")),
    "afd03944d84895626b0825f4ab46907f15f9dadbe4101ec682aa034c7cebc59cfaea9ea9076ede7f4af152e8b2fa9cb6",
  )
  assert_eq(
    bytes_to_hex(@GLib.hmac_sha384(b"Jefe", b"what do ya want for nothing?")),
    "af45d2e376484031617f78d2b58a6b1b9c7ef464f5a01b47e42ec3736322445e8e2240ca5e69e2c78b3239ecfab21649",
  )

  // RFC 4231 HMAC-SHA512 vectors (Test Case 1 & Test Case 2)
  assert_eq(
    bytes_to_hex(@GLib.hmac_sha512(Bytes::make(20, b'\x0b'), b"Hi There")),
    "87aa7cdea5ef619d4ff0b4241a1d6cb02379f4e2ce4ec2787ad0b30545e17cdedaa833b7d6b8a702038b274eaea3f4e4be9d914eeb61f1702e696c203a126854",
  )
  assert_eq(
    bytes_to_hex(@GLib.hmac_sha512(b"Jefe", b"what do ya want for nothing?")),
    "164b7a7bfcf819e2e395fbe73b56e0a387bd64222e831fd610270cd7ea2505549758bf75c05a994a6d034f65f8f0e6fdcaeab1a34d4a6b4b636e070a38bce737",
  )

  // CSPRNG random_bytes
  assert_eq(@GLib.random_bytes(0).length(), 0)
  let r1 = @GLib.random_bytes(32)
  let r2 = @GLib.random_bytes(32)
  assert_eq(r1.length(), 32)
  assert_eq(r2.length(), 32)
  assert_true(r1 != Bytes::make(32, b'\x00'))
  assert_true(r1 != r2)

  // user_locale normalization & precedence
  let keys = ["LC_ALL", "LC_TIME", "LC_NUMERIC", "LC_MESSAGES", "LANG"]
  let saved : Array[(String, String?)] = []
  for k in keys {
    saved.push((k, @GLib.getenv(k)))
    @GLib.unsetenv(k)
  }
  defer (for pair in saved {
    match pair.1 {
      Some(v) => ignore(@GLib.setenv(pair.0, v, true))
      None => @GLib.unsetenv(pair.0)
    }
  })
  ignore(@GLib.setenv("LANG", "ja_JP.UTF-8", true))
  assert_eq(@GLib.user_locale(), "ja-JP")
  ignore(@GLib.setenv("LC_ALL", "C.UTF-8", true))
  assert_eq(@GLib.user_locale(), "ja-JP")
  ignore(@GLib.setenv("LC_MESSAGES", "fr_FR@euro", true))
  assert_eq(@GLib.user_locale(), "fr-FR")
  ignore(@GLib.setenv("LC_ALL", "zh_CN.UTF-8@hans", true))
  assert_eq(@GLib.user_locale(), "zh-CN")
  ignore(@GLib.setenv("LC_ALL", "de_DE@euro.UTF-8", true))
  assert_eq(@GLib.user_locale(), "de-DE")
  for k in keys {
    ignore(@GLib.setenv(k, "C", true))
  }
  assert_true(!@GLib.user_locale().is_empty())
}

///|
test "glib: AppPrefs persistent INI KV (get/set/remove/save/reload, 0 leaks)" {
  let before_boxed = @LinuxRuntime.live_boxed()
  let nonce = @GLib.get_monotonic_time()
  let tmp_dir = @GLib.build_filenamev([
    @GLib.get_tmp_dir(),
    "mbt-linux-prefs-\{nonce}",
  ])

  fn scope() -> Unit raise {
    // 1. Default AppPrefs::open(app_id) resolves under get_user_config_dir()
    let app_id = "org.opraying.linux.wave12-test-\{nonce}"
    let default_prefs = @GLib.AppPrefs::open(app_id)
    assert_true(default_prefs.path().has_prefix(@GLib.get_user_config_dir()))
    assert_eq(default_prefs.get_string("missing"), None)
    assert_eq(default_prefs.get_int("missing"), None)
    assert_eq(default_prefs.get_bool("missing"), None)
    default_prefs.set_string("greeting", "hello-xdg")
    default_prefs.save()
    let default_reloaded = @GLib.AppPrefs::open(app_id)
    assert_eq(default_reloaded.get_string("greeting"), Some("hello-xdg"))
    ignore(@GLib.unlink(default_prefs.path()))
    ignore(@GLib.rmdir(@GLib.path_get_dirname(default_prefs.path())))

    // 2. Isolated directory roundtrip: string (UTF-8), int, bool, remove, overwrite
    let prefs = @GLib.AppPrefs::open("test.app", dir=tmp_dir)
    assert_eq(prefs.get_string("theme"), None)
    prefs.set_string("theme", "dark")
    prefs.set_string("title", "你好 MoonBit 🚀\nline2=ok")
    prefs.set_int("count", -42)
    prefs.set_int("port", 8080)
    prefs.set_bool("enabled", true)
    prefs.set_bool("compact", false)
    prefs.save()
    assert_true(@GLib.file_test(prefs.path(), test_=@GLib.FileTest::exists()))

    let reloaded = @GLib.AppPrefs::open("test.app", dir=tmp_dir)
    assert_eq(reloaded.get_string("theme"), Some("dark"))
    assert_eq(
      reloaded.get_string("title"),
      Some("你好 MoonBit 🚀\nline2=ok"),
    )
    assert_eq(reloaded.get_int("count"), Some(-42))
    assert_eq(reloaded.get_int("port"), Some(8080))
    assert_eq(reloaded.get_bool("enabled"), Some(true))
    assert_eq(reloaded.get_bool("compact"), Some(false))

    // Mutate, remove, and verify invalid conversions return None
    reloaded.set_string("theme", "light")
    reloaded.set_string("bad_int", "not-a-number")
    reloaded.remove("port")
    reloaded.remove("does_not_exist")
    reloaded.save()

    let reloaded2 = @GLib.AppPrefs::open("test.app", dir=tmp_dir)
    assert_eq(reloaded2.get_string("theme"), Some("light"))
    assert_eq(reloaded2.get_int("port"), None)
    assert_eq(reloaded2.get_int("bad_int"), None)
    assert_eq(reloaded2.get_bool("bad_int"), None)
    assert_eq(reloaded2.get_bool("enabled"), Some(true))

    // 3. Corrupt INI on disk starts empty cleanly without raising
    ignore(@GLib.file_set_contents(reloaded2.path(), b"not valid ini [[["))
    let corrupt = @GLib.AppPrefs::open("test.app", dir=tmp_dir)
    assert_eq(corrupt.get_string("theme"), None)

    ignore(@GLib.unlink(reloaded2.path()))
    ignore(@GLib.rmdir(tmp_dir))
  }

  scope()
  assert_eq(@LinuxRuntime.live_boxed(), before_boxed)
}

///|
test "glib: file_get_contents, machine_id, uname_info, executable_path" {
  let nonce = @GLib.get_monotonic_time()
  let tmp_path = @GLib.build_filenamev([
    @GLib.get_tmp_dir(),
    "mbt-glib-read-\{nonce}.txt",
  ])
  let payload = b"hello\x00world\n"
  assert_true(@GLib.file_set_contents(tmp_path, payload))
  assert_eq(@GLib.file_get_contents(tmp_path), payload)
  ignore(@GLib.unlink(tmp_path))

  let missing_err : @LinuxRuntime.GError? = try {
    ignore(@GLib.file_get_contents("\{tmp_path}.missing"))
    None
  } catch {
    e => Some(e)
  }
  assert_true(missing_err is Some(_))

  match @GLib.machine_id() {
    Some(id) => {
      assert_true(!id.is_empty())
      assert_eq(id, id.trim().to_owned())
    }
    None => ()
  }

  let (sysname, release, machine) = @GLib.uname_info().unwrap()
  assert_true(!sysname.is_empty())
  assert_true(!release.is_empty())
  assert_true(!machine.is_empty())

  let exe = @GLib.executable_path().unwrap()
  assert_true(!exe.is_empty())
  assert_true(@GLib.file_test(exe, test_=@GLib.FileTest::exists()))
}

///|
test "glib: Stage 3 Bitfield BitXor/without, VariantView/iter, BytesView, Dir, 0 leaks" {
  let before_box = @LinuxRuntime.live_boxed()
  fn scope() -> Unit raise {
    // 1. Bitfield empty/BitOr/BitXor/without/contains/is_empty
    let a = @GLib.FileTest::exists() | @GLib.FileTest::is_regular()
    assert_true(a.contains(@GLib.FileTest::exists()))
    assert_true(a.contains(@GLib.FileTest::is_regular()))
    let toggled = a ^ @GLib.FileTest::is_regular()
    assert_eq(toggled, @GLib.FileTest::exists())
    let cleared = a.without(@GLib.FileTest::exists())
    assert_eq(cleared, @GLib.FileTest::is_regular())
    assert_true(@GLib.FileTest::empty().is_empty())

    // 2. VariantView + indexing + iter() + ToVariant (Bytes, BytesView, Map)
    let raw_bytes : Bytes = b"xxHelloBytesViewyy"
    let bv : BytesView = raw_bytes[2:raw_bytes.length() - 2]
    assert_eq(@GLib.GBytes::from_bytes_view(bv).to_bytes(), b"HelloBytesView")

    let map : Map[String, @GLib.Variant] = {
      "flag": @GLib.ToVariant::to_variant(true),
      "count": @GLib.ToVariant::to_variant(42),
      "big": @GLib.ToVariant::to_variant(-9L),
      "u": @GLib.ToVariant::to_variant(7U),
      "u64": @GLib.ToVariant::to_variant(99UL),
      "ratio": @GLib.ToVariant::to_variant(1.5),
      "name": @GLib.ToVariant::to_variant("mbt"),
      "tags": @GLib.ToVariant::to_variant(["a", "b"]),
      "blob": @GLib.ToVariant::to_variant(bv),
      "raw": @GLib.ToVariant::to_variant(b"xyz"),
    }
    let dict_v = @GLib.ToVariant::to_variant(map)
    match dict_v.view() {
      Dict(decoded) => {
        match decoded.get("flag").unwrap().view() {
          Bool(v) => assert_eq(v, true)
          _ => abort("expected Bool")
        }
        match decoded.get("count").unwrap().view() {
          Int32(v) => assert_eq(v, 42)
          _ => abort("expected Int32")
        }
        match decoded.get("big").unwrap().view() {
          Int64(v) => assert_eq(v, -9L)
          _ => abort("expected Int64")
        }
        match decoded.get("u").unwrap().view() {
          UInt32(v) => assert_eq(v, 7U)
          _ => abort("expected UInt32")
        }
        match decoded.get("u64").unwrap().view() {
          UInt64(v) => assert_eq(v, 99UL)
          _ => abort("expected UInt64")
        }
        match decoded.get("ratio").unwrap().view() {
          Double(v) => assert_eq(v, 1.5)
          _ => abort("expected Double")
        }
        match decoded.get("name").unwrap().view() {
          String(v) => assert_eq(v, "mbt")
          _ => abort("expected String")
        }
        match decoded.get("tags").unwrap().view() {
          Strv(v) => assert_eq(v, ["a", "b"])
          _ => abort("expected Strv")
        }
        match decoded.get("blob").unwrap().view() {
          Bytes(v) => assert_eq(v, b"HelloBytesView")
          _ => abort("expected Bytes from BytesView")
        }
        match decoded.get("raw").unwrap().view() {
          Bytes(v) => assert_eq(v, b"xyz")
          _ => abort("expected Bytes")
        }
      }
      _ => abort("expected Dict")
    }

    let tup = @GLib.Variant::tuple_of([10, "hi"])
    assert_eq(tup[0].as_int32(), Some(10))
    assert_eq(tup[1].as_string(), Some("hi"))
    assert_eq(tup.iter().count(), 2)
    match tup.view() {
      Tuple(items) => assert_eq(items.length(), 2)
      _ => abort("expected Tuple")
    }

    // 3. file_set_contents_view + Dir::{open_path, read_name_opt, list_names} + with_dir
    let dir_path = @GLib.build_filenamev([
      @GLib.get_tmp_dir(),
      "mbt-linux-stage3-\{@GLib.get_monotonic_time()}",
    ])
    ignore(@GLib.mkdir_with_parents(dir_path, 0o755))
    let fpath = @GLib.build_filenamev([dir_path, "slice.bin"])
    assert_true(@GLib.file_set_contents_view(fpath, bv))
    assert_eq(@GLib.file_get_contents(fpath), b"HelloBytesView")
    let listed = @GLib.Dir::list_names(dir_path)
    assert_eq(listed, ["slice.bin"])
    let seen : Array[String] = @GLib.with_dir(dir_path, fn(d) {
      let out : Array[String] = []
      while true {
        match d.read_name_opt() {
          Some(n) => out.push(n)
          None => break
        }
      }
      out
    })
    assert_eq(seen, ["slice.bin"])
    ignore(@GLib.unlink(fpath))
    ignore(@GLib.rmdir(dir_path))
  }
  scope()
  assert_eq(@LinuxRuntime.live_boxed(), before_box)
}

///|
priv suberror TapTestError {
  Boom
}

///|
test "glib: GBytes[start:end] clamped_view and IsGObject::tap, 0 leaks" {
  let before_box = @LinuxRuntime.live_boxed()
  let before_obj = @LinuxRuntime.live_gobjects()
  fn scope() -> Unit raise {
    let gb = @GLib.GBytes::from_bytes(b"0123456789abcdef")
    assert_eq(gb[4:16].to_bytes(), b"456789abcdef")
    assert_eq(gb[:4].to_bytes(), b"0123")
    assert_eq(gb[12:].to_bytes(), b"cdef")
    assert_eq(gb[:].to_bytes(), b"0123456789abcdef")
    assert_eq(gb[-5:3].to_bytes(), b"012")
    assert_eq(gb[10:100].to_bytes(), b"abcdef")
    assert_eq(gb[8:4].to_bytes(), b"")
    assert_eq(gb[100:200].to_bytes(), b"")
    assert_eq(gb[-10:-2].to_bytes(), b"")

    let c = @LinuxRuntime.new_cancellable()
    let mut seen_name = ""
    let same = c.tap(fn(x) { seen_name = x.type_name() })
    assert_eq(seen_name, "GCancellable")
    assert_eq(same.addr(), c.addr())
    let failed : Result[@LinuxRuntime.GObjectHandle, Error] = Ok(
      c.tap(fn(_x) raise { raise TapTestError::Boom }),
    ) catch {
      e => Err(e)
    }
    assert_true(failed is Err(_))
  }
  scope()
  assert_eq(@LinuxRuntime.live_boxed(), before_box)
  assert_eq(@LinuxRuntime.live_gobjects(), before_obj)
}
