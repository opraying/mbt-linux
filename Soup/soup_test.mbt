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
    assert_eq(msg.uri().to_str(), "http://127.0.0.1:8080/health")

    let req_hdrs = msg.request_headers()
    req_hdrs.append("X-MoonBit-Stack", "opraying/linux")
    assert_eq(req_hdrs.get_one("X-MoonBit-Stack"), Some("opraying/linux"))

    let standalone = @Soup.MessageHeaders::new(
      @Soup.MessageHeadersType::Request,
    )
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
  let seen_header : Ref[String?] = { val: None, }
  let get_res : Ref[(UInt32, String)] = { val: (0U, ""), }
  let post_res : Ref[(UInt32, String)] = { val: (0U, ""), }

  @LinuxRuntime.run_async_with_glib(async fn() {
    let server = @Soup.Server::from_gobject(
      @LinuxRuntime.new_object(@Soup.Server::static_gtype()).unwrap(),
    )
    server.add_handler(None, fn(_srv, smsg, path, _query) {
      let method_ = smsg.get_method()
      if method_ == "GET" && path == "/hello" {
        seen_header.val = smsg.request_headers().get_one("X-Test-Header")
        smsg.response_headers().set_content_type("text/plain")
        smsg
        .response_body()
        .append_bytes(@LinuxRuntime.utf8_bytes("hello from soup"))
        smsg.set_status(200U)
      } else if method_ == "POST" && path == "/echo" {
        let req_bytes = smsg.request_body().flatten()
        smsg.response_headers().set_content_type("application/octet-stream")
        smsg.response_body().append_bytes(req_bytes)
        smsg.set_status(200U)
      } else {
        smsg.set_status(404U)
      }
    })
    defer server.disconnect()
    assert_true(
      server.listen_local(0U, options=@Soup.ServerListenOptions::ipv4_only()),
    )
    let listeners = server.listeners()
    assert_true(listeners.length() > 0)
    let addr : @Gio.InetSocketAddress = @LinuxRuntime.cast(
      listeners[0].local_address(),
    ).unwrap()
    let port = addr.port().to_int()
    let base = "http://127.0.0.1:\{port}"

    let session = @Soup.Session::new()
    get_res.val = session.get_text_async("\{base}/hello", headers=[
      ("X-Test-Header", "mbt-soup-3"),
    ])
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

///|
test "soup: fetch_bytes_async + WebSocket loopback (text, bytes, closed), 0 leaks" {
  let before_obj = @LinuxRuntime.live_gobjects()
  let before_cls = @LinuxRuntime.live_closures()
  let fetch_get_status : Ref[Int32] = { val: 0, }
  let fetch_get_body : Ref[String] = { val: "", }
  let fetch_get_hdr : Ref[String?] = { val: None, }
  let fetch_post_status : Ref[Int32] = { val: 0, }
  let fetch_post_body : Ref[Bytes] = { val: b"", }
  let invalid_url_failed : Ref[Bool] = { val: false, }
  let ws_texts : Array[String] = []
  let ws_bins : Array[Bytes] = []
  let ws_closed : Ref[Bool] = { val: false, }

  @LinuxRuntime.run_async_with_glib(async fn() {
    let server = @Soup.Server::from_gobject(
      @LinuxRuntime.new_object(@Soup.Server::static_gtype()).unwrap(),
    )
    server.add_handler(None, fn(_srv, smsg, path, _query) {
      let m = smsg.get_method()
      if m == "GET" && path == "/fetch" {
        let req_val = smsg.request_headers().get_one("X-Wave").unwrap_or("")
        smsg.response_headers().set_content_type("text/plain")
        smsg.response_headers().append("X-Reply-Wave", req_val)
        smsg.response_body().append_bytes(@LinuxRuntime.utf8_bytes("wave12-ok"))
        smsg.set_status(200U)
      } else if m == "POST" && path == "/echo-bin" {
        let req_bytes = smsg.request_body().flatten()
        let ct = smsg
          .request_headers()
          .get_one("Content-Type")
          .unwrap_or("application/octet-stream")
        smsg.response_headers().set_content_type(ct)
        smsg.response_body().append_bytes(req_bytes)
        smsg.set_status(201U)
      } else {
        smsg.set_status(404U)
      }
    })
    let server_conns : Array[@Soup.WebsocketConnection] = []
    let server_subs : Array[@LinuxRuntime.Subscription] = []
    server.add_websocket_handler(Some("/ws"), None, None, fn(
      _srv,
      _smsg,
      _path,
      sconn,
    ) {
      server_conns.push(sconn)
      server_subs.push(
        sconn.on_text_message(fn(txt) { sconn.send_text("echo:" + txt) }),
      )
      server_subs.push(
        sconn.on_bytes_message(fn(data) { sconn.send_bytes(data) }),
      )
      server_subs.push(sconn.on_closed(fn() { () }))
    })
    defer {
      for sub in server_subs {
        sub.cancel()
      }
      server_subs.clear()
      server_conns.clear()
      server.disconnect()
    }
    assert_true(
      server.listen_local(0U, options=@Soup.ServerListenOptions::ipv4_only()),
    )
    let addr : @Gio.InetSocketAddress = @LinuxRuntime.cast(
      server.listeners()[0].local_address(),
    ).unwrap()
    let port = addr.port().to_int()
    let base = "http://127.0.0.1:\{port}"

    // 1. fetch_bytes_async GET + POST + invalid URL error
    let (st1, hdrs1, body1) = @Soup.fetch_bytes_async("\{base}/fetch", headers=[
      ("X-Wave", "12"),
    ])
    fetch_get_status.val = st1
    fetch_get_body.val = @LinuxRuntime.string_from_utf8(body1)
    for pair in hdrs1 {
      if pair.0.to_lower() == "x-reply-wave" {
        fetch_get_hdr.val = Some(pair.1)
      }
    }

    let payload : Bytes = b"\x00\x01\xfe\xffhello"
    let (st2, _hdrs2, body2) = @Soup.fetch_bytes_async(
      "\{base}/echo-bin",
      method_="POST",
      headers=[("Content-Type", "application/octet-stream")],
      body=Some(payload),
    )
    fetch_post_status.val = st2
    fetch_post_body.val = body2

    ignore(@Soup.fetch_bytes_async("://invalid-url")) catch {
      _ => invalid_url_failed.val = true
    }

    // 2. WebSocket client connect, send_text, send_bytes, on_text_message, on_bytes_message, on_closed
    let ws = @Soup.connect_websocket_async("ws://127.0.0.1:\{port}/ws")
    let sub_txt = ws.on_text_message(fn(t) { ws_texts.push(t) })
    let sub_bin = ws.on_bytes_message(fn(b) { ws_bins.push(b) })
    let sub_cls = ws.on_closed(fn() { ws_closed.val = true })
    ws.send_text("hello-ws")
    ws.send_bytes(b"\xde\xad\xbe\xef")

    let mut ticks = 0
    while (ws_texts.is_empty() || ws_bins.is_empty()) && ticks < 100 {
      ticks += 1
      @LinuxRuntime.sleep_ms(10)
    }
    ws.close(@Soup.WebsocketCloseCode::Normal.to_raw().to_uint16())
    let mut close_ticks = 0
    while !ws_closed.val && close_ticks < 100 {
      close_ticks += 1
      @LinuxRuntime.sleep_ms(10)
    }
    @LinuxRuntime.keep_alive_gobject(ws.as_gobject())
    sub_txt.cancel()
    sub_bin.cancel()
    sub_cls.cancel()
  })

  assert_eq(fetch_get_status.val, 200)
  assert_eq(fetch_get_body.val, "wave12-ok")
  assert_eq(fetch_get_hdr.val, Some("12"))
  assert_eq(fetch_post_status.val, 201)
  assert_eq(fetch_post_body.val, b"\x00\x01\xfe\xffhello")
  assert_true(invalid_url_failed.val)
  assert_eq(ws_texts, ["echo:hello-ws"])
  assert_eq(ws_bins, [b"\xde\xad\xbe\xef"])
  assert_true(ws_closed.val)
  @LinuxRuntime.pump_glib_events_ms(20)
  assert_eq(@LinuxRuntime.live_gobjects(), before_obj)
  assert_eq(@LinuxRuntime.live_closures(), before_cls)
}

///|
test "soup: open_http_stream_async (SSE stream + missing Content-Type) & close_checked, 0 leaks" {
  let before_obj = @LinuxRuntime.live_gobjects()
  let before_cls = @LinuxRuntime.live_closures()
  let sse_status : Ref[Int32] = { val: 0, }
  let sse_ct : Ref[String?] = { val: None, }
  let sse_hdr : Ref[String?] = { val: None, }
  let sse_body : Ref[String] = { val: "", }
  let no_ct_status : Ref[Int32] = { val: 0, }
  let no_ct_val : Ref[String?] = { val: Some("unexpected"), }
  let server_close_codes : Array[Int32] = []
  let server_close_reasons : Array[String] = []

  @LinuxRuntime.run_async_with_glib(async fn() {
    let server = @Soup.Server::from_gobject(
      @LinuxRuntime.new_object(@Soup.Server::static_gtype()).unwrap(),
    )
    server.add_handler(None, fn(_srv, smsg, path, _query) {
      if path == "/sse" {
        smsg
        .response_headers()
        .append("Content-Type", "Text/Event-Stream; charset=utf-8")
        smsg.response_headers().append("X-Stream", "yes")
        let body = smsg.response_body()
        body.append_bytes(
          @LinuxRuntime.utf8_bytes("event: ping\ndata: one\n\n"),
        )
        body.append_bytes(@LinuxRuntime.utf8_bytes("data: two\n\n"))
        smsg.set_status(200U)
      } else if path == "/no-ct" {
        smsg.response_body().append_bytes(b"ok")
        smsg.set_status(200U)
      } else {
        smsg.set_status(404U)
      }
    })
    let server_conns : Array[@Soup.WebsocketConnection] = []
    let server_subs : Array[@LinuxRuntime.Subscription] = []
    server.add_websocket_handler(Some("/ws"), None, None, fn(
      _srv,
      _smsg,
      _path,
      sconn,
    ) {
      server_conns.push(sconn)
      server_subs.push(
        sconn.on_closed(fn() {
          server_close_codes.push(sconn.close_code().to_int())
          server_close_reasons.push(sconn.close_data())
        }),
      )
    })
    defer {
      for sub in server_subs {
        sub.cancel()
      }
      server_subs.clear()
      server_conns.clear()
      server.disconnect()
    }
    assert_true(
      server.listen_local(0U, options=@Soup.ServerListenOptions::ipv4_only()),
    )
    let addr : @Gio.InetSocketAddress = @LinuxRuntime.cast(
      server.listeners()[0].local_address(),
    ).unwrap()
    let port = addr.port().to_int()
    let base = "http://127.0.0.1:\{port}"

    // 1. Streaming SSE response via open_http_stream_async + read_bytes_async
    let (st, ct, hdrs, stream) = @Soup.open_http_stream_async("\{base}/sse")
    sse_status.val = st
    sse_ct.val = ct
    for pair in hdrs {
      if pair.0.to_lower() == "x-stream" {
        sse_hdr.val = Some(pair.1)
      }
    }
    let collected = StringBuilder()
    while true {
      let chunk = stream.read_bytes_async(12UL)
      if chunk.length() == 0 {
        break
      }
      collected.write_string(@LinuxRuntime.string_from_utf8(chunk))
    }
    ignore(stream.close())
    sse_body.val = collected.to_string()

    // 2. Response without Content-Type returns None cleanly
    let (st_no, ct_no, _hdrs_no, stream_no) = @Soup.open_http_stream_async(
      "\{base}/no-ct",
    )
    no_ct_status.val = st_no
    no_ct_val.val = ct_no
    ignore(stream_no.close())

    // 3. WebsocketConnection::close_checked maps 1005 -> 1000
    let ws1 = @Soup.connect_websocket_async("ws://127.0.0.1:\{port}/ws")
    let ws1_closed : Ref[Bool] = { val: false, }
    let sub1 = ws1.on_closed(fn() { ws1_closed.val = true })
    ws1.close_checked(code=1005)
    let mut t1 = 0
    while (!ws1_closed.val || server_close_codes.length() < 1) && t1 < 100 {
      t1 += 1
      @LinuxRuntime.sleep_ms(10)
    }
    @LinuxRuntime.keep_alive_gobject(ws1.as_gobject())
    sub1.cancel()

    // 4. WebsocketConnection::close_checked clamps UTF-8 reason <= 123 bytes
    let ws2 = @Soup.connect_websocket_async("ws://127.0.0.1:\{port}/ws")
    let ws2_closed : Ref[Bool] = { val: false, }
    let sub2 = ws2.on_closed(fn() { ws2_closed.val = true })
    let long_reason = String::make(121, 'a') + "🚀extra"
    ws2.close_checked(code=1000, reason=long_reason)
    let mut t2 = 0
    while (!ws2_closed.val || server_close_codes.length() < 2) && t2 < 100 {
      t2 += 1
      @LinuxRuntime.sleep_ms(10)
    }
    @LinuxRuntime.keep_alive_gobject(ws2.as_gobject())
    sub2.cancel()
  })

  assert_eq(sse_status.val, 200)
  assert_eq(sse_ct.val, Some("text/event-stream"))
  assert_eq(sse_hdr.val, Some("yes"))
  assert_eq(sse_body.val, "event: ping\ndata: one\n\ndata: two\n\n")
  assert_eq(no_ct_status.val, 200)
  assert_eq(no_ct_val.val, None)
  assert_eq(server_close_codes, [1000, 1000])
  assert_eq(server_close_reasons[0], "")
  assert_eq(@LinuxRuntime.utf8_bytes(server_close_reasons[1]).length(), 121)
  assert_eq(server_close_reasons[1], String::make(121, 'a'))
  @LinuxRuntime.pump_glib_events_ms(20)
  assert_eq(@LinuxRuntime.live_gobjects(), before_obj)
  assert_eq(@LinuxRuntime.live_closures(), before_cls)
}
