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
      raise @LinuxRuntime.GError::Failed(
        domain=0U,
        domain_name="soup-uri-error",
        code=0,
        message="Invalid HTTP URL: \{url}",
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
  (status, gbytes.to_bytes())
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
  msg.set_request_body_from_bytes(Some(content_type), bytes=body.to_gbytes())
  let gbytes = self.send_and_read_async(msg, io_priority=priority, cancellable?)
  let status = msg.status().to_raw().reinterpret_as_uint()
  (status, gbytes.to_bytes())
}