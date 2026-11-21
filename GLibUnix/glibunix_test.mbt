///|
test "glibunix: PipeEnd, error_quark, and fd_source_new" {
  assert_eq(@GLibUnix.PipeEnd::Read.to_raw(), 0)
  assert_eq(@GLibUnix.PipeEnd::Write.to_raw(), 1)
  assert_true(@GLibUnix.error_quark() != 0U)
  let src = @GLibUnix.fd_source_new(0, condition=@GLib.IOCondition::in_())
  assert_true(!src.is_destroyed())
  src.destroy()
}
