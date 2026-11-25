///|
test "config: parse translation-config.toml" {
  let src =
    #|gir = "metadata/gir/Gtk-4.0.gir"
    #|pkg_config = ["gtk4"]
    #|soname = "libgtk-4.so.1"
    #|max_version = "4.14"
    #|docs_base = "https://docs.gtk.org/gtk4/"
    #|required-crates = [
    #|  "GLib",
    #|  "GObject",
    #|  "Gio",
    #|]
    #|
    #|[skiplist]
    #|names = ["gtk_init_abi_check", "Widget::dispose"]
    #|
    #|[rename]
    #|init = "gtk_init_raw"
    #|
    #|[nogil]
    #|get_major_version = true
  let cfg = match parse_config("Gtk", src) {
    Ok(c) => c
    Err(e) => abort(e)
  }
  assert_eq(cfg.pkg, "Gtk")
  assert_eq(cfg.stem, "gtk")
  assert_eq(cfg.max_version, "4.14")
  assert_eq(cfg.pkg_config, ["gtk4"])
  assert_eq(cfg.required_crates, ["GLib", "GObject", "Gio"])
  assert_true(cfg.skiplist.contains("Widget::dispose"))
  assert_true(cfg.renames.get("init") == Some("gtk_init_raw"))
  assert_true(cfg.nogil.contains("get_major_version"))
}

///|
test "config: parse lazy_dlopen" {
  let src =
    #|gir = "metadata/gir/WebKit-6.0.gir"
    #|pkg_config = ["webkitgtk-6.0"]
    #|soname = "libwebkitgtk-6.0.so.4"
    #|lazy_dlopen = "libwebkitgtk-6.0.so.4"
  let cfg = match parse_config("WebKit", src) {
    Ok(c) => c
    Err(e) => abort(e)
  }
  assert_eq(cfg.soname, "libwebkitgtk-6.0.so.4")
  assert_eq(cfg.lazy_dlopen, "libwebkitgtk-6.0.so.4")
}
