///|
test "soup: Session, Message, URI & MessageHeaders roundtrip, 0 leaks" {
  let before_obj = @GtkRuntime.live_gobjects()
  let before_cls = @GtkRuntime.live_closures()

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
  assert_eq(@GtkRuntime.live_gobjects(), before_obj)
  assert_eq(@GtkRuntime.live_closures(), before_cls)
}
