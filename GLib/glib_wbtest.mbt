///|
test "glib-wb: crypto checksum/hmac/random bounds and GIL-safe staging" {
  let sub = @LinuxRuntime.on_timeout(5000, fn() { () }, once=true)
  let data : Bytes = b"hello"
  let key : Bytes = b"secret"
  let ok_out : FixedArray[Byte] = FixedArray::make(32, b'\x00')
  let short_out : FixedArray[Byte] = FixedArray::make(8, b'\x55')

  // Valid SHA-256 (alg=2) and HMAC-SHA256
  assert_eq(c_glib_checksum_bytes(2, data, 5, ok_out, 32), 0)
  assert_eq(c_glib_hmac_bytes(2, key, 6, data, 5, ok_out, 32), 0)
  // Empty key (key_len == 0) is valid
  assert_eq(c_glib_hmac_bytes(2, b"", 0, data, 5, ok_out, 32), 0)

  // Out-of-bounds lengths and undersized output buffers must return -1
  assert_eq(c_glib_checksum_bytes(2, data, 999, ok_out, 32), -1)
  assert_eq(c_glib_checksum_bytes(2, data, -1, ok_out, 32), -1)
  assert_eq(c_glib_checksum_bytes(2, data, 5, short_out, 32), -1)
  assert_eq(short_out[0], b'\x55')

  assert_eq(c_glib_hmac_bytes(2, key, 999, data, 5, ok_out, 32), -1)
  assert_eq(c_glib_hmac_bytes(2, key, -1, data, 5, ok_out, 32), -1)
  assert_eq(c_glib_hmac_bytes(2, key, 6, data, 999, ok_out, 32), -1)
  assert_eq(c_glib_hmac_bytes(2, key, 6, data, -1, ok_out, 32), -1)
  assert_eq(c_glib_hmac_bytes(2, key, 6, data, 5, short_out, 32), -1)
  assert_eq(short_out[0], b'\x55')

  // random_bytes bounds
  let rbuf : FixedArray[Byte] = FixedArray::make(16, b'\x00')
  assert_eq(c_linux_random_bytes(rbuf, 0), 0)
  assert_eq(c_linux_random_bytes(rbuf, 16), 0)
  assert_eq(c_linux_random_bytes(rbuf, 17), -1)
  assert_eq(c_linux_random_bytes(rbuf, -1), -1)

  sub.cancel()
  let _ = @LinuxRuntime.main_iterate_pending()
}
