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
  assert_true(c_src.contains("mbt_gtk_tramp_void"))
  assert_true(mbt_src.contains("pub(open) trait IsButton: @GObject.IsObject"))
  assert_true(mbt_src.contains("connect_clicked(Self, (Button) -> Unit"))
  assert_true(mbt_src.contains("pub fn Button::new_with_label"))
  assert_true(mbt_src.contains("pub extend Button with IsButton::"))
  assert_true(emit_link_json(cfg).contains("\"soname\": \"libgtk-4.so.1\""))
  let pkg_src = emit_moon_pkg("opraying/linux", cfg, resolved.imports)
  assert_true(pkg_src.contains("\"opraying/linux/Gio\""))
  assert_true(pkg_src.contains("\"stub-cc-flags\": \"-ffunction-sections -fdata-sections\""))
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
                ty: TBoxed("GLib", "Bytes", "g_bytes_get_type", "g_bytes_ref", "g_bytes_unref"),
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
  assert_true(c_src.contains("static inline void *linux_ref_if_nonnull(void *p)"))
  assert_true(c_src.contains("void * g_bytes_ref(void *);"))
  assert_true(c_src.contains("void *box_1 = linux_unwrap_boxed(arg_1);"))
  assert_true(c_src.contains("linux_ref_if_nonnull(linux_unwrap_gobject(arg_0))"))
  assert_true(c_src.contains("(box_1 != NULL ? g_bytes_ref(box_1) : NULL)"))
}
