///|
test "soup: Session, Message, URI & MessageHeaders roundtrip, 0 leaks" {
  let before_obj = @LinuxRuntime.live_gobjects()
  let before_cls = @LinuxRuntime.live_closures()

  fn scope() -> Unit raise {
    let _session = @Soup.Session::new()
    let msg = @Soup.Message::new("GET", "http://127.0.0.1:8080/health").unwrap()
    assert_eq(msg.get_method(), "GET")
    msg.set_method("POST")
    assert_eq(msg.get_method(), "POST")
    assert_eq(msg.get_uri().to_str(), "http://127.0.0.1:8080/health")

    let req_hdrs = msg.get_request_headers()
    req_hdrs.append("X-MoonBit-Stack", "opraying/linux")
    assert_eq(req_hdrs.get_one("X-MoonBit-Stack"), Some("opraying/linux"))

    let standalone = @Soup.MessageHeaders::new(@Soup.MessageHeadersType::Request)
    standalone.append("Accept", "application/json")
    assert_eq(standalone.get_one("Accept"), Some("application/json"))
  }

  scope()
  assert_eq(@LinuxRuntime.live_gobjects(), before_obj)
  assert_eq(@LinuxRuntime.live_closures(), before_cls)
}

///|
test "soup: Server + Session get_text_async / post_bytes_async loopback, 0 leaks" {
  let before_obj = @LinuxRuntime.live_gobjects()
  let before_cls = @LinuxRuntime.live_closures()
  let seen_header : Ref[String?] = { val: None }
  let get_res : Ref[(UInt, String)] = { val: (0U, "") }
  let post_res : Ref[(UInt, String)] = { val: (0U, "") }

  @LinuxRuntime.run_async_with_glib(async fn() {
    let server = @Soup.Server::from_gobject(
      @LinuxRuntime.new_object(@Soup.Server::static_gtype()).unwrap(),
    )
    server.add_handler(None, fn(_srv, smsg, path, _query) {
      let method_ = smsg.get_method()
      if method_ == "GET" && path == "/hello" {
        seen_header.val = smsg.get_request_headers().get_one("X-Test-Header")
        smsg.get_response_headers().set_content_type("text/plain")
        smsg
        .get_response_body()
        .append_bytes(@GLib.GBytes::from_bytes(@LinuxRuntime.utf8_bytes("hello from soup")))
        smsg.set_status(200U)
      } else if method_ == "POST" && path == "/echo" {
        let req_bytes = smsg.get_request_body().flatten().to_bytes()
        smsg.get_response_headers().set_content_type("application/octet-stream")
        smsg
        .get_response_body()
        .append_bytes(@GLib.GBytes::from_bytes(req_bytes))
        smsg.set_status(200U)
      } else {
        smsg.set_status(404U)
      }
    })
    defer server.disconnect()
    assert_true(
      server.listen_local(0U, options=@Soup.ServerListenOptions::ipv4_only()),
    )
    let listeners = server.get_listeners()
    assert_true(listeners.length() > 0)
    let addr : @Gio.InetSocketAddress = @LinuxRuntime.cast(
      listeners[0].get_local_address(),
    ).unwrap()
    let port = addr.get_port().to_int()
    let base = "http://127.0.0.1:\{port}"

    let session = @Soup.Session::new()
    get_res.val = session.get_text_async(
      "\{base}/hello",
      headers=[("X-Test-Header", "mbt-soup-3")],
    )
    let (p_status, p_bytes) = session.post_bytes_async(
      "\{base}/echo",
      "text/plain",
      "echo-payload-123",
    )
    post_res.val = (p_status, @LinuxRuntime.string_from_utf8(p_bytes))
  })

  assert_eq(seen_header.val, Some("mbt-soup-3"))
  assert_eq(get_res.val, (200U, "hello from soup"))
  assert_eq(post_res.val, (200U, "echo-payload-123"))
  @LinuxRuntime.pump_glib_events_ms(0)
  assert_eq(@LinuxRuntime.live_gobjects(), before_obj)
  assert_eq(@LinuxRuntime.live_closures(), before_cls)
}
