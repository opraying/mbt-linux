///|
test "emit: generates valid C stubs, MoonBit traits, link.json and moon.pkg" {
  let cfg = empty_config("Gtk")
  cfg.gir = "metadata/gir/Gtk-4.0.gir"
  cfg.pkg_config.push("gtk4")
  cfg.soname = "libgtk-4.so.1"
  cfg.docs_base = "https://docs.gtk.org/gtk4/"
  let resolved : ResolvedPackage = {
    cfg,
    ns_name: "Gtk",
    imports: ["GObject", "Gio"],
    classes: [
      {
        pkg: "Gtk",
        name: "Button",
        c_type: "GtkButton",
        get_type_fn: "gtk_button_get_type",
        is_interface: false,
        is_abstract: false,
        doc: "A push button.",
        ancestors: [("GObject", "Object")],
        interfaces: [],
        constructors: [
          {
            kind: "constructor",
            gir_name: "new_with_label",
            mbt_name: "new_with_label",
            c_identifier: "gtk_button_new_with_label",
            doc: "Create button.",
            throws: false,
            nogil: false,
            self_transfer_full: false,
            self_copy_fn: "",
            c_arity: 1,
            out_params: [],
            cb_param: None,
            raw_ret_ty: TGObject("Gtk", "Button"),
            params: [
              {
                name: "label",
                ty: TString(false),
                nullable: false,
                transfer: "none",
                c_type: "const char*",
                c_pos: 0,
                bytes_len_pos: None,
                bytes_len_ty: TUnit,
              },
            ],
            ret_ty: TGObject("Gtk", "Button"),
            ret_nullable: false,
            ret_transfer: "none",
            ret_c_type: "GtkWidget*",
          },
        ],
        methods: [
          {
            kind: "method",
            gir_name: "set_label",
            mbt_name: "set_label",
            c_identifier: "gtk_button_set_label",
            doc: "",
            throws: false,
            nogil: false,
            self_transfer_full: false,
            self_copy_fn: "",
            c_arity: 1,
            out_params: [],
            cb_param: None,
            raw_ret_ty: TUnit,
            params: [
              {
                name: "label",
                ty: TString(false),
                nullable: false,
                transfer: "none",
                c_type: "const char*",
                c_pos: 0,
                bytes_len_pos: None,
                bytes_len_ty: TUnit,
              },
            ],
            ret_ty: TUnit,
            ret_nullable: false,
            ret_transfer: "none",
            ret_c_type: "void",
          },
        ],
        async_methods: [],
        functions: [],
        signals: [
          {
            gir_name: "clicked",
            mbt_name: "connect_clicked",
            doc: "",
            detailed: false,
            params: [],
            ret_ty: TUnit,
          },
        ],
        skips: [],
      },
    ],
    records: [],
    enums: [],
    constants: [],
    functions: [],
    skips: [],
  }
  let tmap = collect_trait_methods(resolved)
  tmap.set("GObject.Object", ["as_gobject_object"])
  let (c_src, mbt_src) = emit_package_sources(resolved, tmap)
  assert_true(c_src.contains("LINUX_GIL_RELEASE_SCOPE"))
  assert_true(c_src.contains("linux_string_to_utf8_buf"))
  assert_true(c_src.contains("mbt_gtk_button_new_with_label"))
  assert_true(c_src.contains("linux_wrap_gobject_none(ret)"))
  assert_true(!c_src.contains("mbt_gtk_tramp_void"))
  assert_true(mbt_src.contains("= \"linux_sig_connect_void\""))
  assert_true(
    mbt_src.contains("pub struct Button(@LinuxRuntime.GObjectHandle)"),
  )
  assert_true(
    mbt_src.contains(
      "pub impl @LinuxRuntime.IsGObject for Button with as_gobject(self) {\n  self.0\n}",
    ),
  )
  assert_true(
    mbt_src.contains(
      "pub impl @LinuxRuntime.GObjectClass for Button with from_gobject(h) {\n  Button(h)\n}",
    ),
  )
  assert_true(
    mbt_src.contains(
      "pub extend Button with @LinuxRuntime.IsGObject::{as_gobject, type_name, is_a, ref_count, is_floating, addr}",
    ),
  )
  assert_true(
    mbt_src.contains(
      "pub fn Button::tap(self : Button, f : (Button) -> Unit raise?) -> Button raise?",
    ),
  )
  assert_true(!mbt_src.contains("priv obj"))
  assert_true(mbt_src.contains("pub(open) trait IsButton: @GObject.IsObject"))
  assert_true(mbt_src.contains("connect_clicked(Self, (Button) -> Unit"))
  assert_true(mbt_src.contains("pub fn Button::new_with_label"))
  assert_true(mbt_src.contains("pub extend Button with IsButton::"))
  assert_true(emit_link_json(cfg).contains("\"soname\": \"libgtk-4.so.1\""))
  let pkg_src = emit_moon_pkg("opraying/linux", cfg, resolved.imports)
  assert_true(pkg_src.contains("\"opraying/linux/Gio\""))
  assert_true(pkg_src.contains("pkgtype(kind: \"library\")"))
  assert_true(
    pkg_src.contains(
      "\"stub-cc-flags\": \"-O2 -DNDEBUG -ffunction-sections -fdata-sections\"",
    ),
  )
  cfg.allow_experimental_packages = true
  cfg.extra_imports.push("moonbitlang/core/async/io")
  let exp_pkg_src = emit_moon_pkg("opraying/linux", cfg, resolved.imports)
  assert_true(exp_pkg_src.contains("\"moonbitlang/core/async/io\""))
  assert_true(exp_pkg_src.contains("\"allow-experimental-packages\": true"))
}

///|
test "emit: transfer-full GObject and Boxed params retain/copy ownership" {
  let cfg = empty_config("Gtk")
  cfg.gir = "metadata/gir/Gtk-4.0.gir"
  let resolved : ResolvedPackage = {
    cfg,
    ns_name: "Gtk",
    imports: ["GObject", "GLib"],
    classes: [
      {
        pkg: "Gtk",
        name: "Holder",
        c_type: "GtkHolder",
        get_type_fn: "gtk_holder_get_type",
        is_interface: false,
        is_abstract: false,
        doc: "",
        ancestors: [("GObject", "Object")],
        interfaces: [],
        constructors: [],
        methods: [
          {
            kind: "method",
            gir_name: "take_both",
            mbt_name: "take_both",
            c_identifier: "gtk_holder_take_both",
            doc: "",
            throws: false,
            nogil: false,
            self_transfer_full: false,
            self_copy_fn: "",
            c_arity: 2,
            out_params: [],
            cb_param: None,
            raw_ret_ty: TUnit,
            params: [
              {
                name: "obj",
                ty: TGObject("GObject", "Object"),
                nullable: false,
                transfer: "full",
                c_type: "GObject*",
                c_pos: 0,
                bytes_len_pos: None,
                bytes_len_ty: TUnit,
              },
              {
                name: "data",
                ty: TBoxed(
                  "GLib", "Bytes", "g_bytes_get_type", "g_bytes_ref", "g_bytes_unref",
                ),
                nullable: false,
                transfer: "full",
                c_type: "GBytes*",
                c_pos: 1,
                bytes_len_pos: None,
                bytes_len_ty: TUnit,
              },
            ],
            ret_ty: TUnit,
            ret_nullable: false,
            ret_transfer: "none",
            ret_c_type: "void",
          },
        ],
        async_methods: [],
        functions: [],
        signals: [],
        skips: [],
      },
    ],
    records: [],
    enums: [],
    constants: [],
    functions: [],
    skips: [],
  }
  let tmap = collect_trait_methods(resolved)
  tmap.set("GObject.Object", ["as_gobject_object"])
  let (c_src, _) = emit_package_sources(resolved, tmap)
  assert_true(c_src.contains("void *g_object_ref(void *);"))
  assert_true(
    c_src.contains("static inline void *linux_ref_if_nonnull(void *p)"),
  )
  assert_true(c_src.contains("void * g_bytes_ref(void *);"))
  assert_true(c_src.contains("void *box_1 = linux_unwrap_boxed(arg_1);"))
  assert_true(
    c_src.contains("linux_ref_if_nonnull(linux_unwrap_gobject(arg_0))"),
  )
  assert_true(c_src.contains("(box_1 != NULL ? g_bytes_ref(box_1) : NULL)"))
}

///|
fn test_param(
  name : String,
  ty : MbtTypeKind,
  nullable~ : Bool = false,
) -> ResolvedParam {
  {
    name,
    ty,
    nullable,
    transfer: "none",
    c_type: "",
    c_pos: 0,
    bytes_len_pos: None,
    bytes_len_ty: TUnit,
  }
}

///|
test "emit: routes shared signal shapes to LinuxRuntime and keeps custom shapes local" {
  let cfg = empty_config("Gtk")
  cfg.gir = "metadata/gir/Gtk-4.0.gir"
  let resolved : ResolvedPackage = {
    cfg,
    ns_name: "Gtk",
    imports: ["GObject", "GLib", "Gdk"],
    classes: [
      {
        pkg: "Gtk",
        name: "Widget",
        c_type: "GtkWidget",
        get_type_fn: "gtk_widget_get_type",
        is_interface: false,
        is_abstract: false,
        doc: "",
        ancestors: [("GObject", "Object")],
        interfaces: [],
        constructors: [],
        methods: [],
        async_methods: [],
        functions: [],
        signals: [
          {
            gir_name: "show",
            mbt_name: "connect_show",
            doc: "",
            detailed: false,
            params: [],
            ret_ty: TUnit,
          },
          {
            gir_name: "child-added",
            mbt_name: "connect_child_added",
            doc: "",
            detailed: false,
            params: [test_param("child", TGObject("Gtk", "Widget"))],
            ret_ty: TUnit,
          },
          {
            gir_name: "child-maybe",
            mbt_name: "connect_child_maybe",
            doc: "",
            detailed: false,
            params: [
              test_param("child", TGObject("Gtk", "Widget"), nullable=true),
            ],
            ret_ty: TUnit,
          },
          {
            gir_name: "match-str",
            mbt_name: "connect_match_str",
            doc: "",
            detailed: false,
            params: [test_param("text", TString(false))],
            ret_ty: TBool,
          },
          {
            gir_name: "status-changed",
            mbt_name: "connect_status_changed",
            doc: "",
            detailed: false,
            params: [test_param("text", TString(false), nullable=true)],
            ret_ty: TUnit,
          },
          {
            gir_name: "orient",
            mbt_name: "connect_orient",
            doc: "",
            detailed: false,
            params: [test_param("o", TEnum("Gtk", "Orientation"))],
            ret_ty: TUnit,
          },
          {
            gir_name: "mods",
            mbt_name: "connect_mods",
            doc: "",
            detailed: false,
            params: [test_param("m", TBitfield("Gdk", "ModifierType"))],
            ret_ty: TUnit,
          },
          {
            gir_name: "triple-u32",
            mbt_name: "connect_triple_u32",
            doc: "",
            detailed: false,
            params: [
              test_param("a", TU32),
              test_param("b", TU32),
              test_param("c", TU32),
            ],
            ret_ty: TUnit,
          },
          {
            gir_name: "bytes-ready",
            mbt_name: "connect_bytes_ready",
            doc: "",
            detailed: false,
            params: [
              test_param(
                "data",
                TBoxed(
                  "GLib", "Bytes", "g_bytes_get_type", "g_bytes_ref", "g_bytes_unref",
                ),
              ),
            ],
            ret_ty: TUnit,
          },
          {
            gir_name: "maybe-str-bool",
            mbt_name: "connect_maybe_str_bool",
            doc: "",
            detailed: false,
            params: [test_param("text", TString(false), nullable=true)],
            ret_ty: TBool,
          },
        ],
        skips: [],
      },
    ],
    records: [],
    enums: [],
    constants: [],
    functions: [],
    skips: [],
  }
  let tmap = collect_trait_methods(resolved)
  tmap.set("GObject.Object", ["as_gobject_object"])
  let (c_src, mbt_src) = emit_package_sources(resolved, tmap)
  assert_true(!c_src.contains("mbt_gtk_tramp_void\n"))
  assert_true(!c_src.contains("mbt_gtk_tramp_void("))
  assert_true(!c_src.contains("mbt_gtk_connect_void("))
  assert_true(!c_src.contains("mbt_gtk_tramp_void_obj"))
  assert_true(!c_src.contains("mbt_gtk_tramp_bool_str("))
  assert_true(!c_src.contains("mbt_gtk_tramp_void_str_opt"))
  assert_true(!c_src.contains("mbt_gtk_tramp_void_enum"))
  assert_true(!c_src.contains("mbt_gtk_tramp_void_bits"))
  assert_true(!c_src.contains("mbt_gtk_tramp_void_u32_u32_u32"))

  assert_true(mbt_src.contains("c_connect_sig_void("))
  assert_true(mbt_src.contains("= \"linux_sig_connect_void\""))
  assert_true(mbt_src.contains("= \"linux_sig_connect_void_obj\""))
  assert_true(mbt_src.contains("= \"linux_sig_connect_bool_str\""))
  assert_true(mbt_src.contains("= \"linux_sig_connect_void_str_opt\""))
  assert_true(mbt_src.contains("= \"linux_sig_connect_void_i32\""))
  assert_true(mbt_src.contains("= \"linux_sig_connect_void_u32\""))
  assert_true(mbt_src.contains("= \"linux_sig_connect_void_u32_u32_u32\""))

  assert_true(c_src.contains("mbt_gtk_tramp_void_box_glib_bytes("))
  assert_true(c_src.contains("mbt_gtk_connect_void_box_glib_bytes("))
  assert_true(mbt_src.contains("= \"mbt_gtk_connect_void_box_glib_bytes\""))
  assert_true(c_src.contains("mbt_gtk_tramp_bool_str_opt("))
  assert_true(c_src.contains("mbt_gtk_connect_bool_str_opt("))
  assert_true(mbt_src.contains("= \"mbt_gtk_connect_bool_str_opt\""))
}

///|
test "emit: async method with nullable cancellable auto-creates cancellable when None" {
  let cfg = empty_config("Gio")
  cfg.gir = "metadata/gir/Gio-2.0.gir"
  let resolved : ResolvedPackage = {
    cfg,
    ns_name: "Gio",
    imports: ["GObject"],
    classes: [
      {
        pkg: "Gio",
        name: "File",
        c_type: "GFile",
        get_type_fn: "g_file_get_type",
        is_interface: true,
        is_abstract: false,
        doc: "",
        ancestors: [("GObject", "Object")],
        interfaces: [],
        constructors: [],
        methods: [],
        async_methods: [
          {
            mbt_name: "read_async",
            start_c_id: "g_file_read_async",
            finish_c_id: "g_file_read_finish",
            doc: "",
            throws: true,
            finish_extra_nulls: 0,
            c_arity: 4,
            cb_c_pos: 2,
            userdata_c_pos: 3,
            cancellable_idx: Some(1),
            params: [
              test_param("io_priority", TI32),
              test_param(
                "cancellable",
                TGObject("Gio", "Cancellable"),
                nullable=true,
              ),
            ],
            ret_ty: TUnit,
            ret_nullable: false,
            ret_transfer: "none",
          },
          {
            mbt_name: "flush_async",
            start_c_id: "g_file_flush_async",
            finish_c_id: "g_file_flush_finish",
            doc: "",
            throws: false,
            finish_extra_nulls: 0,
            c_arity: 3,
            cb_c_pos: 1,
            userdata_c_pos: 2,
            cancellable_idx: Some(0),
            params: [
              test_param(
                "cancellable",
                TGObject("Gio", "Cancellable"),
                nullable=false,
              ),
            ],
            ret_ty: TUnit,
            ret_nullable: false,
            ret_transfer: "none",
          },
          {
            mbt_name: "ping_async",
            start_c_id: "g_file_ping_async",
            finish_c_id: "g_file_ping_finish",
            doc: "",
            throws: false,
            finish_extra_nulls: 0,
            c_arity: 2,
            cb_c_pos: 0,
            userdata_c_pos: 1,
            cancellable_idx: None,
            params: [],
            ret_ty: TUnit,
            ret_nullable: false,
            ret_transfer: "none",
          },
        ],
        functions: [],
        signals: [],
        skips: [],
      },
    ],
    records: [],
    enums: [],
    constants: [],
    functions: [],
    skips: [],
  }
  let tmap = collect_trait_methods(resolved)
  tmap.set("GObject.Object", ["as_gobject_object"])
  let (_, mbt_src) = emit_package_sources(resolved, tmap)
  assert_true(
    mbt_src.contains("Some(c) => @LinuxRuntime.IsGObject::as_gobject(c)"),
  )
  assert_true(mbt_src.contains("None => @LinuxRuntime.new_cancellable()"))
  assert_true(mbt_src.contains("let res = box_.wait(cancellable=arg_1)"))
  assert_true(mbt_src.contains("let res = box_.wait(cancellable=arg_0)"))
  assert_true(mbt_src.contains("let res = box_.wait()"))
  assert_true(!mbt_src.contains("gobject_or_none(cancellable"))
  assert_true(!mbt_src.contains("None => box_.wait()"))
}

///|
fn test_callable(
  kind : String,
  mbt_name : String,
  c_id : String,
  params : Array[ResolvedParam],
) -> ResolvedCallable {
  {
    kind,
    gir_name: mbt_name,
    mbt_name,
    c_identifier: c_id,
    doc: "",
    throws: false,
    nogil: false,
    self_transfer_full: false,
    self_copy_fn: "",
    c_arity: params.length(),
    out_params: [],
    cb_param: None,
    raw_ret_ty: TUnit,
    params,
    ret_ty: TUnit,
    ret_nullable: false,
    ret_transfer: "none",
    ret_c_type: "void",
  }
}

///|
test "emit: finish_extra_nulls emits NULL slots and trailing TBitfield becomes optional" {
  let cfg = empty_config("Gtk")
  cfg.gir = "metadata/gir/Gtk-4.0.gir"
  let resolved : ResolvedPackage = {
    cfg,
    ns_name: "Gtk",
    imports: ["GObject", "Gio"],
    classes: [
      {
        pkg: "Gtk",
        name: "Application",
        c_type: "GtkApplication",
        get_type_fn: "gtk_application_get_type",
        is_interface: false,
        is_abstract: false,
        doc: "",
        ancestors: [("GObject", "Object")],
        interfaces: [],
        constructors: [
          {
            ..test_callable("constructor", "new", "gtk_application_new", [
              test_param("application_id", TString(false), nullable=true),
              test_param("flags", TBitfield("Gio", "ApplicationFlags")),
            ]),
            raw_ret_ty: TGObject("Gtk", "Application"),
            ret_ty: TGObject("Gtk", "Application"),
            ret_c_type: "GtkApplication*",
          },
        ],
        methods: [
          test_callable("method", "launch", "gtk_application_launch", [
            test_param("uri", TString(false)),
            test_param("flags", TBitfield("Gio", "ApplicationFlags")),
          ]),
          test_callable("method", "set_flags", "gtk_application_set_flags", [
            test_param("uri", TString(false)),
            test_param("flags", TBitfield("Gio", "ApplicationFlags")),
          ]),
          test_callable("method", "only_bits", "gtk_application_only_bits", [
            test_param("flags", TBitfield("Gio", "ApplicationFlags")),
          ]),
        ],
        async_methods: [
          {
            mbt_name: "accept_async",
            start_c_id: "g_socket_listener_accept_async",
            finish_c_id: "g_socket_listener_accept_finish",
            doc: "",
            throws: true,
            finish_extra_nulls: 1,
            c_arity: 2,
            cb_c_pos: 0,
            userdata_c_pos: 1,
            cancellable_idx: None,
            params: [],
            ret_ty: TUnit,
            ret_nullable: false,
            ret_transfer: "none",
          },
        ],
        functions: [],
        signals: [],
        skips: [],
      },
    ],
    records: [],
    enums: [],
    constants: [],
    functions: [],
    skips: [],
  }
  let tmap = collect_trait_methods(resolved)
  tmap.set("GObject.Object", ["as_gobject_object"])
  let (c_src, mbt_src) = emit_package_sources(resolved, tmap)
  // finish_extra_nulls: 1 with throws: true
  assert_true(
    c_src.contains(
      "g_socket_listener_accept_finish(void *, void *, void *, void **);",
    ),
  )
  assert_true(
    c_src.contains(
      "g_socket_listener_accept_finish(linux_unwrap_gobject(self_h), linux_unwrap_gobject(res_h), NULL, &gerr);",
    ),
  )
  // inherent constructor: a leading nullable stays positional `T?` (D10/L3);
  // the trailing TBitfield is optional with an ::empty() default
  assert_true(
    mbt_src.contains(
      "pub fn Application::new(application_id : String?, flags? : @Gio.ApplicationFlags = @Gio.ApplicationFlags::empty()) -> Application",
    ),
  )
  // trait method: trailing TBitfield optional in trait & impl without default, unwrapped with match
  assert_true(
    mbt_src.contains(
      "  launch(Self, String, flags? : @Gio.ApplicationFlags) -> Unit = _",
    ),
  )
  assert_true(
    mbt_src.contains(
      "impl IsApplication with launch(self, uri : String, flags? : @Gio.ApplicationFlags)",
    ),
  )
  assert_true(mbt_src.contains("match flags { Some(f) => f.raw; None => 0U }"))
  // set_* and 1-arg methods stay positional
  assert_true(
    mbt_src.contains(
      "  set_flags(Self, String, @Gio.ApplicationFlags) -> Unit = _",
    ),
  )
  assert_true(
    mbt_src.contains("  only_bits(Self, @Gio.ApplicationFlags) -> Unit = _"),
  )
}

///|
test "emit: lazy_dlopen emits empty pkg_config link.json and thread-safe dlsym C stubs" {
  let cfg = empty_config("WebKit")
  cfg.gir = "metadata/gir/WebKit-6.0.gir"
  cfg.pkg_config.push("webkitgtk-6.0")
  cfg.soname = "libwebkitgtk-6.0.so.4"
  cfg.lazy_dlopen = "libwebkitgtk-6.0.so.4"
  let resolved : ResolvedPackage = {
    cfg,
    ns_name: "WebKit",
    imports: ["GObject"],
    classes: [
      {
        pkg: "WebKit",
        name: "WebView",
        c_type: "WebKitWebView",
        get_type_fn: "webkit_web_view_get_type",
        is_interface: false,
        is_abstract: false,
        doc: "",
        ancestors: [("GObject", "Object")],
        interfaces: [],
        constructors: [
          {
            ..test_callable("constructor", "new", "webkit_web_view_new", []),
            raw_ret_ty: TGObject("WebKit", "WebView"),
            ret_ty: TGObject("WebKit", "WebView"),
            ret_c_type: "GtkWidget*",
          },
        ],
        methods: [],
        async_methods: [],
        functions: [],
        signals: [],
        skips: [],
      },
    ],
    records: [],
    enums: [],
    constants: [],
    functions: [
      {
        ..test_callable(
          "function",
          "get_major_version",
          "webkit_get_major_version",
          [],
        ),
        raw_ret_ty: TU32,
        ret_ty: TU32,
        ret_c_type: "guint",
      },
    ],
    skips: [],
  }
  let tmap = collect_trait_methods(resolved)
  tmap.set("GObject.Object", ["as_gobject_object"])
  let (c_src, _) = emit_package_sources(resolved, tmap)
  assert_true(c_src.contains("#include <dlfcn.h>"))
  assert_true(c_src.contains("#include <pthread.h>"))
  assert_true(
    c_src.contains("dlopen(\"libwebkitgtk-6.0.so.4\", RTLD_LAZY | RTLD_LOCAL)"),
  )
  assert_true(c_src.contains("pthread_once(&mbt_dl_once, mbt_dl_init)"))
  assert_true(
    c_src.contains("MOONBIT_FFI_EXPORT int32_t mbt_webkit_is_available(void)"),
  )
  assert_true(c_src.contains("dlsym(mbt_dl_handle, \"webkit_web_view_new\")"))
  assert_true(
    c_src.contains("dlsym(mbt_dl_handle, \"webkit_get_major_version\")"),
  )
  assert_true(
    c_src.contains("dlsym(mbt_dl_handle, \"webkit_web_view_get_type\")"),
  )
  assert_true(!c_src.contains("void * webkit_web_view_new(void);"))
  assert_true(!c_src.contains("unsigned webkit_get_major_version(void);"))
  let link_json = emit_link_json(cfg)
  assert_true(link_json.contains("\"pkg_config\": []"))
  assert_true(link_json.contains("\"lazy_soname\": \"libwebkitgtk-6.0.so.4\""))
  assert_true(!link_json.contains("\"soname\":"))
}

///|
test "emit: tuple-struct Boxed wrapper and IsGObject::tap collision skip" {
  let cfg = empty_config("Gtk")
  cfg.gir = "metadata/gir/Gtk-4.0.gir"
  let resolved : ResolvedPackage = {
    cfg,
    ns_name: "Gtk",
    imports: ["GObject"],
    classes: [
      {
        pkg: "Gtk",
        name: "Pad",
        c_type: "GtkPad",
        get_type_fn: "gtk_pad_get_type",
        is_interface: false,
        is_abstract: false,
        doc: "",
        ancestors: [("GObject", "Object")],
        interfaces: [],
        constructors: [],
        methods: [test_callable("method", "tap", "gtk_pad_tap", [])],
        async_methods: [],
        functions: [],
        signals: [],
        skips: [],
      },
    ],
    records: [
      {
        pkg: "Gtk",
        name: "Point",
        c_type: "GtkPoint",
        get_type_fn: "gtk_point_get_type",
        copy_fn: "gtk_point_copy",
        free_fn: "gtk_point_free",
        is_fundamental: false,
        has_subtypes: false,
        parent_fundamental: None,
        ancestors: [],
        struct_size: 8,
        doc: "",
        fields: [
          { name: "x", ty: TI32, c_type: "gint", writable: true, },
          { name: "y", ty: TI32, c_type: "gint", writable: true, },
        ],
        constructors: [],
        methods: [],
        functions: [],
        skips: [],
      },
    ],
    enums: [],
    constants: [],
    functions: [],
    skips: [],
  }
  let tmap = collect_trait_methods(resolved)
  tmap.set("GObject.Object", ["as_gobject_object"])
  let (_, mbt_src) = emit_package_sources(resolved, tmap)
  assert_true(mbt_src.contains("pub struct Point(@LinuxRuntime.BoxedHandle)"))
  assert_true(
    mbt_src.contains(
      "pub fn Point::from_boxed(handle : @LinuxRuntime.BoxedHandle) -> Point {\n  Point(handle)\n}",
    ),
  )
  assert_true(
    mbt_src.contains(
      "pub fn Point::as_boxed(self : Point) -> @LinuxRuntime.BoxedHandle {\n  self.0\n}",
    ),
  )
  assert_true(
    mbt_src.contains(
      "pub impl @LinuxRuntime.BoxedClass for Point with from_boxed(h) {\n  Point(h)\n}",
    ),
  )
  assert_true(mbt_src.contains("  Point(c_Point_new_fields(x, y))\n"))
  assert_true(
    mbt_src.contains(
      "  let v = c_Point_get_x(self.0)\n  @LinuxRuntime.keep_alive_boxed(self.0)",
    ),
  )
  assert_true(!mbt_src.contains("priv handle"))
  assert_true(
    mbt_src.contains(
      "pub extend Pad with @LinuxRuntime.IsGObject::{as_gobject, type_name, is_a, ref_count, is_floating, addr}\n",
    ),
  )
  assert_true(!mbt_src.contains("pub fn Pad::tap("))
  assert_true(
    mbt_src.contains("pub extend Pad with IsPad::{as_gtk_pad, tap}\n"),
  )
}
