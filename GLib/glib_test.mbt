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
  let dt = @GLib.DateTime::new_from_iso8601("2026-11-21T12:30:45Z", default_tz=tz).unwrap()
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
  assert_true(
    kf.load_from_data(data, data.length().to_uint64()),
  )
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
  assert_true(
    @GLib.Regex::match_simple(
      "[0-9]+",
      "abc123def",
    ),
  )
  assert_true(
    !@GLib.Regex::match_simple(
      "[0-9]+",
      "abcdef",
    ),
  )
  let rx = @GLib.Regex::new(
    "[0-9]+",
  )
  assert_eq(rx.pattern(), "[0-9]+")
  let replaced = rx.replace("a12b", 4L, 0, "X")
  assert_eq(replaced, "aXb")

  let ml = @GLib.MainLoop::new(None, false)
  let ran : Ref[Bool] = { val: false }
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
    let rx = @GLib.Regex::new(
      "[,;]+",
    )
    assert_eq(
      rx.split("alpha,beta;gamma"),
      ["alpha", "beta", "gamma"],
    )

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
    let rx = @GLib.Regex::new(
      "[0-9]+",
    )
    let mut hits = 0
    let mut first_pos : (Int, Int)? = None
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
test "glib: ToVariant (dict_of, tuple_of) and ToBytes, 0 leaks" {
  let before = @LinuxRuntime.live_boxed()
  fn scope() -> Unit raise {
    let dict = @GLib.Variant::dict_of([
      ("s", ("k" : String)),
      ("i", (42 : Int)),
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
      (7 : Int),
      (99L : Int64),
      (12U : UInt),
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

    assert_eq(glib_test_gbytes_roundtrip(("MoonBit 你好" : String)), @LinuxRuntime.utf8_bytes("MoonBit 你好"))
    assert_eq(glib_test_gbytes_roundtrip((b"\x01\x02\xff" : Bytes)), b"\x01\x02\xff")
    let gb = @GLib.GBytes::from_bytes(b"direct")
    assert_eq(glib_test_gbytes_roundtrip(gb), b"direct")

    // LNX-10 Variant ay/o/h/u/t/tuple/a{sa{sv}} + KeyFile::groups
    let vb = @GLib.Variant::from_bytes(b"\xde\xad\xbe\xef")
    assert_eq(vb.as_bytes(), Some(b"\xde\xad\xbe\xef"))
    let vo = @GLib.Variant::from_object_path("/org/opraying/Test")
    assert_eq(vo.as_object_path(), Some("/org/opraying/Test"))
    let vh = @GLib.Variant::from_handle(3)
    assert_eq(vh.as_handle(), Some(3))
    assert_eq(@GLib.Variant::from_uint32(77U).as_uint32(), Some(77U))
    assert_eq(@GLib.Variant::from_uint64(88UL).as_uint64(), Some(88UL))

    let tup2 = @GLib.Variant::tuple_of([
      ("k" : String),
      (b"\x01\x02" : Bytes),
    ])
    let items = tup2.as_tuple().unwrap()
    assert_eq(items.length(), 2)
    assert_eq(items[1].as_bytes(), Some(b"\x01\x02"))

    let nested = @GLib.Variant::from_nested_dict([
      ("/obj/1", [("iface.A", @GLib.Variant::from_dict([("count", @GLib.Variant::from_int32(5))]))]),
    ])
    let m = nested.as_nested_dict().unwrap()
    assert_true(m.contains("/obj/1"))
  }
  scope()
  assert_eq(@LinuxRuntime.live_boxed(), before)
}