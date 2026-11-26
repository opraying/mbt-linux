///|
/// - **Overlay**: raii-async
///
/// Hand-written async & ergonomic helpers for `Soup` (libsoup-3.0).

///|
fn make_message(
  method_ : String,
  url : String,
  headers? : Array[(String, String)],
) -> Message raise @LinuxRuntime.GError {
  let msg = match Message::new(method_, url) {
    Some(m) => m
    None =>
      raise @LinuxRuntime.GError::new(
        "soup-uri-error",
        0,
        "Invalid HTTP URL: \{url}",
      )
  }
  match headers {
    Some(hdrs) => {
      let req_hdrs = msg.request_headers()
      for pair in hdrs {
        req_hdrs.append(pair.0, pair.1)
      }
    }
    None => ()
  }
  msg
}

///|
/// Perform an async HTTP GET returning `(status_code, body_bytes)`.
pub async fn Session::get_bytes_async(
  self : Session,
  url : String,
  headers? : Array[(String, String)],
  priority~ : Int32 = 0,
  cancellable? : &@Gio.IsCancellable,
) -> (UInt32, Bytes) raise @LinuxRuntime.GError {
  let msg = make_message("GET", url, headers?)
  let gbytes = self.send_and_read_async(msg, io_priority=priority, cancellable?)
  let status = msg.status().to_raw().reinterpret_as_uint()
  (status, gbytes)
}

///|
/// Perform an async HTTP GET returning `(status_code, utf8_body)`.
pub async fn Session::get_text_async(
  self : Session,
  url : String,
  headers? : Array[(String, String)],
  priority~ : Int32 = 0,
  cancellable? : &@Gio.IsCancellable,
) -> (UInt32, String) raise @LinuxRuntime.GError {
  let (status, bytes) = self.get_bytes_async(
    url,
    headers?,
    priority~,
    cancellable?,
  )
  (status, @LinuxRuntime.string_from_utf8(bytes))
}

///|
/// Perform an async HTTP POST with `content_type` and `body`, returning `(status_code, response_bytes)`.
pub async fn Session::post_bytes_async(
  self : Session,
  url : String,
  content_type : String,
  body : &@GLib.ToBytes,
  headers? : Array[(String, String)],
  priority~ : Int32 = 0,
  cancellable? : &@Gio.IsCancellable,
) -> (UInt32, Bytes) raise @LinuxRuntime.GError {
  let msg = make_message("POST", url, headers?)
  msg.set_request_body_from_bytes(Some(content_type), bytes=body.to_bytes())
  let gbytes = self.send_and_read_async(msg, io_priority=priority, cancellable?)
  let status = msg.status().to_raw().reinterpret_as_uint()
  (status, gbytes)
}

///|
/// Perform an async HTTP request returning `(status_code, response_headers, body_bytes)`.
pub async fn fetch_bytes_async(
  url : String,
  method_~ : String = "GET",
  headers~ : Array[(String, String)] = [],
  body~ : Bytes? = None,
  session? : Session,
  cancellable? : &@Gio.IsCancellable,
) -> (Int32, Array[(String, String)], Bytes) raise @LinuxRuntime.GError {
  let sess = match session {
    Some(s) => s
    None => Session::new()
  }
  let msg = make_message(method_, url, headers~)
  match body {
    Some(b) => msg.set_request_body_from_bytes(None, bytes=b)
    None => ()
  }
  let resp_bytes = sess.send_and_read_async(msg, cancellable?)
  @LinuxRuntime.keep_alive_gobject(sess.as_gobject())
  let status = msg.status().to_raw()
  let resp_headers : Array[(String, String)] = []
  msg.response_headers().foreach(fn(k, v) { resp_headers.push((k, v)) })
  (status, resp_headers, resp_bytes)
}

///|
/// Connect a WebSocket client to `url` (`ws://` or `wss://`).
pub async fn connect_websocket_async(
  url : String,
  protocols~ : Array[String] = [],
  headers~ : Array[(String, String)] = [],
  origin? : String,
  session? : Session,
  cancellable? : &@Gio.IsCancellable,
) -> WebsocketConnection raise @LinuxRuntime.GError {
  let sess = match session {
    Some(s) => s
    None => Session::new()
  }
  let msg = make_message("GET", url, headers~)
  let conn = if protocols.is_empty() {
    sess.websocket_connect_async(msg, origin?, cancellable?)
  } else {
    sess.websocket_connect_async(msg, origin?, protocols~, cancellable?)
  }
  @LinuxRuntime.keep_alive_gobject(sess.as_gobject())
  conn
}

///|
/// Subscribe to incoming UTF-8 text WebSocket messages on `self`.
pub fn WebsocketConnection::on_text_message(
  self : WebsocketConnection,
  f : (String) -> Unit,
) -> @LinuxRuntime.Subscription {
  self
  .connect_message(fn(_conn, data_type, gbytes) {
    if WebsocketDataType::from_raw(data_type) == WebsocketDataType::Text {
      f(@LinuxRuntime.string_from_utf8(gbytes.to_bytes()))
    }
  })
  .to_subscription(self)
}

///|
/// Subscribe to incoming binary WebSocket messages on `self`.
pub fn WebsocketConnection::on_bytes_message(
  self : WebsocketConnection,
  f : (Bytes) -> Unit,
) -> @LinuxRuntime.Subscription {
  self
  .connect_message(fn(_conn, data_type, gbytes) {
    if WebsocketDataType::from_raw(data_type) == WebsocketDataType::Binary {
      f(gbytes.to_bytes())
    }
  })
  .to_subscription(self)
}

///|
/// Subscribe to WebSocket `"closed"` events on `self`.
pub fn WebsocketConnection::on_closed(
  self : WebsocketConnection,
  f : () -> Unit,
) -> @LinuxRuntime.Subscription {
  self.connect_closed(fn(_conn) { f() }).to_subscription(self)
}

///|
/// Perform an async HTTP request returning `(status_code, content_type, response_headers, stream)`
/// using `Soup.Session::send_async`, so callers can stream incremental chunks via
/// `@Gio.InputStream::read_bytes_async` (e.g. SSE).
pub async fn open_http_stream_async(
  url : String,
  method_~ : String = "GET",
  headers~ : Array[(String, String)] = [],
  body~ : Bytes? = None,
  session? : Session,
  cancellable? : &@Gio.IsCancellable,
) -> (Int32, String?, Array[(String, String)], @Gio.InputStream) raise @LinuxRuntime.GError {
  let sess = match session {
    Some(s) => s
    None => Session::new()
  }
  let msg = make_message(method_, url, headers~)
  match body {
    Some(b) => msg.set_request_body_from_bytes(None, bytes=b)
    None => ()
  }
  let stream = sess.send_async(msg, cancellable?)
  @LinuxRuntime.keep_alive_gobject(sess.as_gobject())
  let status = msg.status().to_raw()
  let resp_hdrs = msg.response_headers()
  let resp_headers : Array[(String, String)] = []
  resp_hdrs.foreach(fn(k, v) { resp_headers.push((k, v)) })
  let content_type : String? = match resp_hdrs.get_one("Content-Type") {
    Some(raw) => {
      let mime = match raw.find(";") {
        Some(i) => raw[:i].trim().to_owned()
        None => raw.trim().to_owned()
      }
      if mime.is_empty() {
        None
      } else {
        Some(mime.to_lower())
      }
    }
    None => None
  }
  (status, content_type, resp_headers, stream)
}

///|
/// Send a binary WebSocket message on `self`.
pub fn WebsocketConnection::send_bytes(
  self : WebsocketConnection,
  data : Bytes,
) -> Unit {
  self.send_message(WebsocketDataType::Binary, data)
}

///|
fn truncate_utf8_bytes(s : String, max_bytes : Int32) -> String {
  if max_bytes <= 0 || s.is_empty() {
    return ""
  }
  if @LinuxRuntime.utf8_bytes(s).length() <= max_bytes {
    return s
  }
  let buf = StringBuilder()
  let mut used = 0
  for ch in s {
    let cp = ch.to_int()
    let ch_bytes = if cp <= 0x7F {
      1
    } else if cp <= 0x7FF {
      2
    } else if cp <= 0xFFFF {
      3
    } else {
      4
    }
    if used + ch_bytes > max_bytes {
      break
    }
    buf.write_char(ch)
    used += ch_bytes
  }
  buf.to_string()
}

///|
/// Close `self`, mapping RFC 6455 `1005` (`NoStatus`) -> `1000` (`Normal`)
/// and clamping UTF-8 `reason` to `<= 123` bytes before calling `close`.
pub fn WebsocketConnection::close_checked(
  self : WebsocketConnection,
  code~ : Int32 = 1000,
  reason~ : String = "",
) -> Unit {
  let effective_code = if code == 1005 || code < 0 || code > 65535 {
    WebsocketCloseCode::Normal.to_raw()
  } else {
    code
  }
  let clamped_reason = truncate_utf8_bytes(reason, 123)
  if clamped_reason.is_empty() {
    self.close(effective_code.to_uint16())
  } else {
    self.close(effective_code.to_uint16(), data=clamped_reason)
  }
}
