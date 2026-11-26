///|
test "gtksource: init, LanguageManager, StyleSchemeManager, Buffer, View, 0 leaks" {
  assert_true(@Gtk.init_check())
  @GtkSource.init_()
  let before_obj = @LinuxRuntime.live_gobjects()
  let before_cls = @LinuxRuntime.live_closures()

  fn scope() -> Unit raise {
    let lm = @GtkSource.LanguageManager::get_default()
    let langs = lm.language_ids().unwrap()
    assert_true(langs.length() > 0)
    let c_lang = lm.guess_language(Some("hello.c")).unwrap()
    assert_eq(c_lang.id(), "c")

    let sm = @GtkSource.StyleSchemeManager::get_default()
    let schemes = sm.scheme_ids().unwrap()
    assert_true(schemes.length() > 0)

    let buf = @GtkSource.Buffer::new_with_language(c_lang)
    buf.as_gtk_text_buffer().set_text("int main(void) { return 0; }\n", -1)
    assert_eq(buf.language().unwrap().id(), "c")

    let view = @GtkSource.View::new_with_buffer(buf)
    view.set_show_line_numbers(true)
    view.set_highlight_current_line(true)
    assert_true(view.show_line_numbers())
    assert_true(view.highlight_current_line())
  }

  scope()
  assert_eq(@LinuxRuntime.live_gobjects(), before_obj)
  assert_eq(@LinuxRuntime.live_closures(), before_cls)
}
