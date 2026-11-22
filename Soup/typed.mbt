///|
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
  priority? : Int = 0,
  cancellable? : &@Gio.IsCancellable,
) -> (UInt, Bytes) raise @LinuxRuntime.GError {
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
  priority? : Int = 0,
  cancellable? : &@Gio.IsCancellable,
) -> (UInt, String) raise @LinuxRuntime.GError {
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
  priority? : Int = 0,
  cancellable? : &@Gio.IsCancellable,
) -> (UInt, Bytes) raise @LinuxRuntime.GError {
  let msg = make_message("POST", url, headers?)
  msg.set_request_body_from_bytes(Some(content_type), bytes=body.to_gbytes().to_bytes())
  let gbytes = self.send_and_read_async(msg, io_priority=priority, cancellable?)
  let status = msg.status().to_raw().reinterpret_as_uint()
  (status, gbytes)
}

///|
/// Perform an async HTTP request returning `(status_code, response_headers, body_bytes)`.
pub async fn fetch_bytes_async(
  url : String,
  method_? : String = "GET",
  headers? : Array[(String, String)] = [],
  body? : Bytes? = None,
  session? : Session,
  cancellable? : &@Gio.IsCancellable,
) -> (Int, Array[(String, String)], Bytes) raise @LinuxRuntime.GError {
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
  protocols? : Array[String] = [],
  headers? : Array[(String, String)] = [],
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
/// Send a binary WebSocket message on `self`.
pub fn WebsocketConnection::send_bytes(
  self : WebsocketConnection,
  data : Bytes,
) -> Unit {
  self.send_message(WebsocketDataType::Binary, data)
}