# `opraying/linux/Portal`

Pure MoonBit `async` bindings for the XDG Desktop Portal D-Bus specification (`org.freedesktop.portal.Desktop`), built directly over `opraying/linux/Gio` (`bus_get_async`, `DBusConnection::call_method_async`) and `opraying/linux/GLib` (`Variant`).

## Highlights
- `PortalClient::connect_session_async`
- `PortalClient::read_color_scheme_async` (`org.freedesktop.appearance` / `color-scheme`)
- `PortalClient::read_setting_async`
- `PortalClient::add_notification_async` / `remove_notification_async`
- `PortalClient::open_uri_async`
- `PortalClient::open_file_request_async`
