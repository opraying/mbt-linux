///|
/// - **Overlay**: raii-async
///
/// Pure D-Bus System Tray (`org.kde.StatusNotifierItem` + minimal
/// `com.canonical.dbusmenu`) export helper built directly over
/// `Gio::DBusConnection::export_xml_interface` with **0 extra `.so` `DT_NEEDED`**.

///|
/// `org.kde.StatusNotifierItem` item status.
#derive(Eq, Debug)
pub(all) enum TrayStatus {
  Passive
  Active
  NeedsAttention
}

///|
pub extend TrayStatus with Eq::{equal, not_equal}

///|
pub extend TrayStatus with @debug.Debug::{to_repr}

///|
/// Convert `TrayStatus` to its D-Bus wire string.
pub fn TrayStatus::to_dbus_string(self : TrayStatus) -> String {
  match self {
    Passive => "Passive"
    Active => "Active"
    NeedsAttention => "NeedsAttention"
  }
}

///|
/// `org.kde.StatusNotifierItem` item category.
#derive(Eq, Debug)
pub(all) enum TrayCategory {
  ApplicationStatus
  Communications
  SystemServices
  Hardware
}

///|
pub extend TrayCategory with Eq::{equal, not_equal}

///|
pub extend TrayCategory with @debug.Debug::{to_repr}

///|
/// Convert `TrayCategory` to its D-Bus wire string.
pub fn TrayCategory::to_dbus_string(self : TrayCategory) -> String {
  match self {
    ApplicationStatus => "ApplicationStatus"
    Communications => "Communications"
    SystemServices => "SystemServices"
    Hardware => "Hardware"
  }
}

///|
/// Raw icon pixmap in network byte order (`ARGB32` big-endian) as required by
/// `org.kde.StatusNotifierItem` (`IconPixmap : a(iiay)`).
#derive(Eq, Debug)
pub(all) struct TrayPixmap {
  width : Int32
  height : Int32
  argb32_be : Bytes
}

///|
pub extend TrayPixmap with Eq::{equal, not_equal}

///|
pub extend TrayPixmap with @debug.Debug::{to_repr}

///|
/// Convert straight `RGBA8` (`[R, G, B, A]`, `width * height * 4` bytes) into a
/// `TrayPixmap` in network byte order (`[A, R, G, B]`).
pub fn TrayPixmap::from_rgba8(
  width : Int32,
  height : Int32,
  rgba : Bytes,
) -> TrayPixmap {
  if width <= 0 || height <= 0 {
    return { width: 0, height: 0, argb32_be: Bytes::make(0, b'\x00'), }
  }
  let expected = width * height * 4
  if rgba.length() < expected {
    return { width: 0, height: 0, argb32_be: Bytes::make(0, b'\x00'), }
  }
  let out = FixedArray::make(expected, b'\x00')
  let mut i = 0
  while i < expected {
    out[i + 0] = rgba[i + 3] // A
    out[i + 1] = rgba[i + 0] // R
    out[i + 2] = rgba[i + 1] // G
    out[i + 3] = rgba[i + 2] // B
    i += 4
  }
  { width, height, argb32_be: Bytes::from_array(out), }
}

///|
/// Menu entry for `com.canonical.dbusmenu`.
pub(all) struct TrayMenuItem {
  id : Int32
  label : String
  enabled : Bool
  visible : Bool
  is_separator : Bool
  toggle_type : String
  toggle_state : Int32
  icon_name : String
  children : Array[TrayMenuItem]
}

///|
/// Construct a standard clickable `TrayMenuItem`.
pub fn TrayMenuItem::new(
  id : Int32,
  label : String,
  enabled~ : Bool = true,
  visible~ : Bool = true,
  icon_name~ : String = "",
  children~ : Array[TrayMenuItem] = [],
) -> TrayMenuItem {
  {
    id,
    label,
    enabled,
    visible,
    is_separator: false,
    toggle_type: "",
    toggle_state: -1,
    icon_name,
    children,
  }
}

///|
/// Construct a checkmark toggle `TrayMenuItem`.
pub fn TrayMenuItem::checkbox(
  id : Int32,
  label : String,
  checked : Bool,
  enabled~ : Bool = true,
  visible~ : Bool = true,
) -> TrayMenuItem {
  {
    id,
    label,
    enabled,
    visible,
    is_separator: false,
    toggle_type: "checkmark",
    toggle_state: if checked {
      1
    } else {
      0
    },
    icon_name: "",
    children: [],
  }
}

///|
/// Construct a menu separator `TrayMenuItem`.
pub fn TrayMenuItem::separator(id : Int32) -> TrayMenuItem {
  {
    id,
    label: "",
    enabled: true,
    visible: true,
    is_separator: true,
    toggle_type: "",
    toggle_state: -1,
    icon_name: "",
    children: [],
  }
}

///|
/// Introspection XML for `org.kde.StatusNotifierItem`.
pub let sni_introspection_xml : String =
  #|<node>
  #|  <interface name="org.kde.StatusNotifierItem">
  #|    <method name="ContextMenu">
  #|      <arg name="x" type="i" direction="in"/>
  #|      <arg name="y" type="i" direction="in"/>
  #|    </method>
  #|    <method name="Activate">
  #|      <arg name="x" type="i" direction="in"/>
  #|      <arg name="y" type="i" direction="in"/>
  #|    </method>
  #|    <method name="SecondaryActivate">
  #|      <arg name="x" type="i" direction="in"/>
  #|      <arg name="y" type="i" direction="in"/>
  #|    </method>
  #|    <method name="Scroll">
  #|      <arg name="delta" type="i" direction="in"/>
  #|      <arg name="orientation" type="s" direction="in"/>
  #|    </method>
  #|    <signal name="NewTitle"/>
  #|    <signal name="NewIcon"/>
  #|    <signal name="NewAttentionIcon"/>
  #|    <signal name="NewOverlayIcon"/>
  #|    <signal name="NewToolTip"/>
  #|    <signal name="NewStatus">
  #|      <arg name="status" type="s"/>
  #|    </signal>
  #|    <property name="Category" type="s" access="read"/>
  #|    <property name="Id" type="s" access="read"/>
  #|    <property name="Title" type="s" access="read"/>
  #|    <property name="Status" type="s" access="read"/>
  #|    <property name="WindowId" type="u" access="read"/>
  #|    <property name="IconName" type="s" access="read"/>
  #|    <property name="IconPixmap" type="a(iiay)" access="read"/>
  #|    <property name="OverlayIconName" type="s" access="read"/>
  #|    <property name="OverlayIconPixmap" type="a(iiay)" access="read"/>
  #|    <property name="AttentionIconName" type="s" access="read"/>
  #|    <property name="AttentionIconPixmap" type="a(iiay)" access="read"/>
  #|    <property name="ToolTip" type="(sa(iiay)ss)" access="read"/>
  #|    <property name="ItemIsMenu" type="b" access="read"/>
  #|    <property name="Menu" type="o" access="read"/>
  #|  </interface>
  #|</node>

///|
/// Introspection XML for `com.canonical.dbusmenu`.
pub let dbusmenu_introspection_xml : String =
  #|<node>
  #|  <interface name="com.canonical.dbusmenu">
  #|    <method name="GetLayout">
  #|      <arg name="parentId" type="i" direction="in"/>
  #|      <arg name="recursionDepth" type="i" direction="in"/>
  #|      <arg name="propertyNames" type="as" direction="in"/>
  #|      <arg name="revision" type="u" direction="out"/>
  #|      <arg name="layout" type="(ia{sv}av)" direction="out"/>
  #|    </method>
  #|    <method name="GetGroupProperties">
  #|      <arg name="ids" type="ai" direction="in"/>
  #|      <arg name="propertyNames" type="as" direction="in"/>
  #|      <arg name="properties" type="a(ia{sv})" direction="out"/>
  #|    </method>
  #|    <method name="GetProperty">
  #|      <arg name="id" type="i" direction="in"/>
  #|      <arg name="name" type="s" direction="in"/>
  #|      <arg name="value" type="v" direction="out"/>
  #|    </method>
  #|    <method name="Event">
  #|      <arg name="id" type="i" direction="in"/>
  #|      <arg name="eventId" type="s" direction="in"/>
  #|      <arg name="data" type="v" direction="in"/>
  #|      <arg name="timestamp" type="u" direction="in"/>
  #|    </method>
  #|    <method name="EventGroup">
  #|      <arg name="events" type="a(isvu)" direction="in"/>
  #|      <arg name="idErrors" type="ai" direction="out"/>
  #|    </method>
  #|    <method name="AboutToShow">
  #|      <arg name="id" type="i" direction="in"/>
  #|      <arg name="needUpdate" type="b" direction="out"/>
  #|    </method>
  #|    <method name="AboutToShowGroup">
  #|      <arg name="ids" type="ai" direction="in"/>
  #|      <arg name="updatesNeeded" type="ai" direction="out"/>
  #|      <arg name="idErrors" type="ai" direction="out"/>
  #|    </method>
  #|    <signal name="ItemsPropertiesUpdated">
  #|      <arg name="updatedProps" type="a(ia{sv})"/>
  #|      <arg name="removedProps" type="a(ias)"/>
  #|    </signal>
  #|    <signal name="LayoutUpdated">
  #|      <arg name="revision" type="u"/>
  #|      <arg name="parent" type="i"/>
  #|    </signal>
  #|    <signal name="ItemActivationRequested">
  #|      <arg name="id" type="i"/>
  #|      <arg name="timestamp" type="u"/>
  #|    </signal>
  #|    <property name="Version" type="u" access="read"/>
  #|    <property name="TextDirection" type="s" access="read"/>
  #|    <property name="Status" type="s" access="read"/>
  #|    <property name="IconThemePath" type="as" access="read"/>
  #|  </interface>
  #|</node>

///|
/// Build an `a(iiay)` GVariant for `StatusNotifierItem` pixmap properties.
pub fn build_sni_pixmap_variant(pixmap : TrayPixmap?) -> @GLib.Variant {
  let b = @GLib.VariantBuilder::new(@GLib.VariantType::new("a(iiay)"))
  match pixmap {
    Some(p) =>
      if p.width > 0 &&
        p.height > 0 &&
        p.argb32_be.length() >= p.width * p.height * 4 {
        b.add_value(
          @GLib.Variant::from_tuple([
            @GLib.Variant::new_int32(p.width),
            @GLib.Variant::new_int32(p.height),
            @GLib.Variant::from_bytes(p.argb32_be),
          ]),
        )
      }
    None => ()
  }
  b.end()
}

///|
fn build_dbusmenu_item_props(item : TrayMenuItem) -> @GLib.Variant {
  let entries : Array[(String, @GLib.Variant)] = []
  if item.is_separator {
    entries.push(("type", @GLib.Variant::new_string("separator")))
    entries.push(("visible", @GLib.Variant::new_boolean(item.visible)))
  } else {
    entries.push(("type", @GLib.Variant::new_string("standard")))
    entries.push(("label", @GLib.Variant::new_string(item.label)))
    entries.push(("enabled", @GLib.Variant::new_boolean(item.enabled)))
    entries.push(("visible", @GLib.Variant::new_boolean(item.visible)))
    if !item.icon_name.is_empty() {
      entries.push(("icon-name", @GLib.Variant::new_string(item.icon_name)))
    }
    if !item.toggle_type.is_empty() {
      entries.push(("toggle-type", @GLib.Variant::new_string(item.toggle_type)))
      entries.push(
        ("toggle-state", @GLib.Variant::new_int32(item.toggle_state)),
      )
    }
    if !item.children.is_empty() {
      entries.push(("children-display", @GLib.Variant::new_string("submenu")))
    }
  }
  @GLib.Variant::from_dict(entries)
}

///|
fn find_menu_item(
  items : Array[TrayMenuItem],
  target_id : Int32,
) -> TrayMenuItem? {
  for item in items {
    if item.id == target_id {
      return Some(item)
    }
    if !item.children.is_empty() {
      match find_menu_item(item.children, target_id) {
        Some(found) => return Some(found)
        None => ()
      }
    }
  }
  None
}

///|
fn build_dbusmenu_node_variant(
  id : Int32,
  props : @GLib.Variant,
  children : Array[TrayMenuItem],
  depth : Int32,
) -> @GLib.Variant {
  let cb = @GLib.VariantBuilder::new(@GLib.VariantType::new("av"))
  if depth != 0 {
    let next_depth = if depth < 0 { -1 } else { depth - 1 }
    for ch in children {
      let node = build_dbusmenu_node_variant(
        ch.id,
        build_dbusmenu_item_props(ch),
        ch.children,
        next_depth,
      )
      cb.add_value(@GLib.Variant::new_variant(node))
    }
  }
  @GLib.Variant::from_tuple([@GLib.Variant::new_int32(id), props, cb.end()])
}

///|
/// Build a `com.canonical.dbusmenu` `(ia{sv}av)` layout node starting from
/// `parent_id` (`0` = root menu).
pub fn build_dbusmenu_layout_variant(
  items : Array[TrayMenuItem],
  parent_id~ : Int32 = 0,
  recursion_depth~ : Int32 = -1,
) -> @GLib.Variant {
  if parent_id == 0 {
    let root_props = @GLib.Variant::from_dict([
      ("children-display", @GLib.Variant::new_string("submenu")),
    ])
    return build_dbusmenu_node_variant(0, root_props, items, recursion_depth)
  }
  match find_menu_item(items, parent_id) {
    Some(item) =>
      build_dbusmenu_node_variant(
        item.id,
        build_dbusmenu_item_props(item),
        item.children,
        recursion_depth,
      )
    None =>
      build_dbusmenu_node_variant(
        parent_id,
        @GLib.Variant::from_dict([]),
        [],
        0,
      )
  }
}

///|
priv struct SniState {
  id : String
  category : TrayCategory
  mut title : String
  mut status : TrayStatus
  mut icon_name : String
  mut icon_pixmap : TrayPixmap?
  mut tooltip_title : String
  mut tooltip_body : String
  item_is_menu : Bool
  menu_path : String
  mut menu_items : Array[TrayMenuItem]
  mut revision : UInt32
}

///|
/// Exported D-Bus System Tray item (`org.kde.StatusNotifierItem` +
/// `com.canonical.dbusmenu`). Call `unregister()` when tearing down.
pub struct StatusNotifierItem {
  priv conn : DBusConnection
  priv object_path : String
  priv menu_path : String
  priv state : SniState
  priv mut sni_reg_id : UInt32
  priv mut menu_reg_id : UInt32
}

///|
/// Export both `org.kde.StatusNotifierItem` (at `object_path`) and
/// `com.canonical.dbusmenu` (at `menu_path`) on `conn`.
pub fn StatusNotifierItem::export_on(
  conn : DBusConnection,
  id~ : String,
  title~ : String = "",
  icon_name~ : String = "",
  icon_pixmap? : TrayPixmap,
  category~ : TrayCategory = TrayCategory::ApplicationStatus,
  status~ : TrayStatus = TrayStatus::Active,
  tooltip_title~ : String = "",
  tooltip_body~ : String = "",
  item_is_menu~ : Bool = false,
  object_path~ : String = "/StatusNotifierItem",
  menu_path~ : String = "/MenuBar",
  menu_items~ : Array[TrayMenuItem] = [],
  on_activate? : (Int32, Int32) -> Unit,
  on_secondary_activate? : (Int32, Int32) -> Unit,
  on_context_menu? : (Int32, Int32) -> Unit,
  on_scroll? : (Int32, String) -> Unit,
  on_menu_click? : (Int32) -> Unit,
) -> StatusNotifierItem raise @LinuxRuntime.GError {
  let state : SniState = {
    id,
    category,
    title,
    status,
    icon_name,
    icon_pixmap,
    tooltip_title: if tooltip_title.is_empty() {
      title
    } else {
      tooltip_title
    },
    tooltip_body,
    item_is_menu,
    menu_path,
    menu_items: menu_items.copy(),
    revision: 1U,
  }
  let sni_reg_id = conn.export_xml_interface(
    object_path,
    sni_introspection_xml,
    "org.kde.StatusNotifierItem",
    fn(_c, _sender, _path, _iface, method_name, params, inv) {
      match method_name {
        "Activate" => {
          let x = if params.n_children() >= 1UL {
            params.get_child_value(0UL).as_int32().unwrap_or(0)
          } else {
            0
          }
          let y = if params.n_children() >= 2UL {
            params.get_child_value(1UL).as_int32().unwrap_or(0)
          } else {
            0
          }
          match on_activate {
            Some(cb) => cb(x, y)
            None => ()
          }
          inv.return_value(None)
        }
        "SecondaryActivate" => {
          let x = if params.n_children() >= 1UL {
            params.get_child_value(0UL).as_int32().unwrap_or(0)
          } else {
            0
          }
          let y = if params.n_children() >= 2UL {
            params.get_child_value(1UL).as_int32().unwrap_or(0)
          } else {
            0
          }
          match on_secondary_activate {
            Some(cb) => cb(x, y)
            None => ()
          }
          inv.return_value(None)
        }
        "ContextMenu" => {
          let x = if params.n_children() >= 1UL {
            params.get_child_value(0UL).as_int32().unwrap_or(0)
          } else {
            0
          }
          let y = if params.n_children() >= 2UL {
            params.get_child_value(1UL).as_int32().unwrap_or(0)
          } else {
            0
          }
          match on_context_menu {
            Some(cb) => cb(x, y)
            None => ()
          }
          inv.return_value(None)
        }
        "Scroll" => {
          let delta = if params.n_children() >= 1UL {
            params.get_child_value(0UL).as_int32().unwrap_or(0)
          } else {
            0
          }
          let orient = if params.n_children() >= 2UL {
            params.get_child_value(1UL).as_string().unwrap_or("vertical")
          } else {
            "vertical"
          }
          match on_scroll {
            Some(cb) => cb(delta, orient)
            None => ()
          }
          inv.return_value(None)
        }
        _ =>
          inv.return_dbus_error(
            "org.freedesktop.DBus.Error.UnknownMethod",
            "Unknown StatusNotifierItem method: \{method_name}",
          )
      }
    },
    on_get_property=fn(_c, _sender, _path, _iface, prop_name) {
      match prop_name {
        "Category" =>
          Some(@GLib.Variant::new_string(state.category.to_dbus_string()))
        "Id" => Some(@GLib.Variant::new_string(state.id))
        "Title" => Some(@GLib.Variant::new_string(state.title))
        "Status" =>
          Some(@GLib.Variant::new_string(state.status.to_dbus_string()))
        "WindowId" => Some(@GLib.Variant::new_uint32(0U))
        "IconName" => Some(@GLib.Variant::new_string(state.icon_name))
        "IconPixmap" => Some(build_sni_pixmap_variant(state.icon_pixmap))
        "OverlayIconName" => Some(@GLib.Variant::new_string(""))
        "OverlayIconPixmap" => Some(build_sni_pixmap_variant(None))
        "AttentionIconName" => Some(@GLib.Variant::new_string(""))
        "AttentionIconPixmap" => Some(build_sni_pixmap_variant(None))
        "ToolTip" =>
          Some(
            @GLib.Variant::from_tuple([
              @GLib.Variant::new_string(state.icon_name),
              build_sni_pixmap_variant(None),
              @GLib.Variant::new_string(state.tooltip_title),
              @GLib.Variant::new_string(state.tooltip_body),
            ]),
          )
        "ItemIsMenu" => Some(@GLib.Variant::new_boolean(state.item_is_menu))
        "Menu" => Some(@GLib.Variant::new_object_path(state.menu_path))
        _ => None
      }
    },
  )

  let menu_reg_id = {
    errdefer ignore(conn.unregister_object(sni_reg_id))
    conn.export_xml_interface(
      menu_path,
      dbusmenu_introspection_xml,
      "com.canonical.dbusmenu",
      fn(_c, _sender, _path, _iface, method_name, params, inv) {
        match method_name {
          "GetLayout" => {
            let parent_id = if params.n_children() >= 1UL {
              params.get_child_value(0UL).as_int32().unwrap_or(0)
            } else {
              0
            }
            let depth = if params.n_children() >= 2UL {
              params.get_child_value(1UL).as_int32().unwrap_or(-1)
            } else {
              -1
            }
            let layout = build_dbusmenu_layout_variant(
              state.menu_items,
              parent_id~,
              recursion_depth=depth,
            )
            inv.return_value(
              Some(
                @GLib.Variant::from_tuple([
                  @GLib.Variant::new_uint32(state.revision),
                  layout,
                ]),
              ),
            )
          }
          "GetGroupProperties" => {
            let out_b = @GLib.VariantBuilder::new(
              @GLib.VariantType::new("a(ia{sv})"),
            )
            if params.n_children() >= 1UL {
              let ids_v = params.get_child_value(0UL)
              let n = ids_v.n_children().to_int()
              for i in 0..<n {
                let mid = ids_v
                  .get_child_value(i.to_uint64())
                  .as_int32()
                  .unwrap_or(0)
                if mid == 0 {
                  let rp = @GLib.Variant::from_dict([
                    ("children-display", @GLib.Variant::new_string("submenu")),
                  ])
                  out_b.add_value(
                    @GLib.Variant::from_tuple([@GLib.Variant::new_int32(0), rp]),
                  )
                } else {
                  match find_menu_item(state.menu_items, mid) {
                    Some(item) =>
                      out_b.add_value(
                        @GLib.Variant::from_tuple([
                          @GLib.Variant::new_int32(item.id),
                          build_dbusmenu_item_props(item),
                        ]),
                      )
                    None => ()
                  }
                }
              }
            }
            inv.return_value(Some(@GLib.Variant::from_tuple([out_b.end()])))
          }
          "GetProperty" => {
            let mid = if params.n_children() >= 1UL {
              params.get_child_value(0UL).as_int32().unwrap_or(0)
            } else {
              0
            }
            let prop = if params.n_children() >= 2UL {
              params.get_child_value(1UL).as_string().unwrap_or("")
            } else {
              ""
            }
            let val : @GLib.Variant = match
              find_menu_item(state.menu_items, mid) {
              Some(item) =>
                match prop {
                  "label" => @GLib.Variant::new_string(item.label)
                  "enabled" => @GLib.Variant::new_boolean(item.enabled)
                  "visible" => @GLib.Variant::new_boolean(item.visible)
                  "type" =>
                    @GLib.Variant::new_string(
                      if item.is_separator {
                        "separator"
                      } else {
                        "standard"
                      },
                    )
                  "icon-name" => @GLib.Variant::new_string(item.icon_name)
                  "toggle-type" => @GLib.Variant::new_string(item.toggle_type)
                  "toggle-state" => @GLib.Variant::new_int32(item.toggle_state)
                  _ => @GLib.Variant::new_string("")
                }
              None => @GLib.Variant::new_string("")
            }
            inv.return_value(
              Some(@GLib.Variant::from_tuple([@GLib.Variant::new_variant(val)])),
            )
          }
          "Event" => {
            let mid = if params.n_children() >= 1UL {
              params.get_child_value(0UL).as_int32().unwrap_or(0)
            } else {
              0
            }
            let event_id = if params.n_children() >= 2UL {
              params.get_child_value(1UL).as_string().unwrap_or("")
            } else {
              ""
            }
            if event_id == "clicked" {
              match on_menu_click {
                Some(cb) => cb(mid)
                None => ()
              }
            }
            inv.return_value(None)
          }
          "EventGroup" => {
            if params.n_children() >= 1UL {
              let events = params.get_child_value(0UL)
              let n = events.n_children().to_int()
              for i in 0..<n {
                let ev = events.get_child_value(i.to_uint64())
                if ev.n_children() >= 2UL {
                  let mid = ev.get_child_value(0UL).as_int32().unwrap_or(0)
                  let eid = ev.get_child_value(1UL).as_string().unwrap_or("")
                  if eid == "clicked" {
                    match on_menu_click {
                      Some(cb) => cb(mid)
                      None => ()
                    }
                  }
                }
              }
            }
            let empty_ai = @GLib.VariantBuilder::new(
              @GLib.VariantType::new("ai"),
            ).end()
            inv.return_value(Some(@GLib.Variant::from_tuple([empty_ai])))
          }
          "AboutToShow" =>
            inv.return_value(
              Some(
                @GLib.Variant::from_tuple([@GLib.Variant::new_boolean(false)]),
              ),
            )
          "AboutToShowGroup" => {
            let empty1 = @GLib.VariantBuilder::new(@GLib.VariantType::new("ai")).end()
            let empty2 = @GLib.VariantBuilder::new(@GLib.VariantType::new("ai")).end()
            inv.return_value(Some(@GLib.Variant::from_tuple([empty1, empty2])))
          }
          _ =>
            inv.return_dbus_error(
              "org.freedesktop.DBus.Error.UnknownMethod",
              "Unknown dbusmenu method: \{method_name}",
            )
        }
      },
      on_get_property=fn(_c, _sender, _path, _iface, prop_name) {
        match prop_name {
          "Version" => Some(@GLib.Variant::new_uint32(3U))
          "TextDirection" => Some(@GLib.Variant::new_string("ltr"))
          "Status" => Some(@GLib.Variant::new_string("normal"))
          "IconThemePath" => Some(@GLib.Variant::from_strv([]))
          _ => None
        }
      },
    )
  }

  { conn, object_path, menu_path, state, sni_reg_id, menu_reg_id, }
}

///|
/// Register `self` with the desktop's `org.kde.StatusNotifierWatcher` service.
/// Returns `true` if the watcher accepted registration, or `false` gracefully
/// when no watcher daemon is running (e.g. headless environments).
pub async fn StatusNotifierItem::register_with_watcher_async(
  self : StatusNotifierItem,
  service_name? : String,
  cancellable? : &IsCancellable,
) -> Bool noraise {
  if self.sni_reg_id == 0U {
    return false
  }
  let target = match service_name {
    Some(s) => s
    None =>
      if self.object_path == "/StatusNotifierItem" {
        self.conn.unique_name().unwrap_or(self.object_path)
      } else {
        self.object_path
      }
  }
  ignore(
    self.conn.call_method_async(
      Some("org.kde.StatusNotifierWatcher"),
      "/StatusNotifierWatcher",
      "org.kde.StatusNotifierWatcher",
      "RegisterStatusNotifierItem",
      parameters=@GLib.Variant::tuple_of([target]),
      cancellable?,
    ) catch {
      _ => return false
    },
  )
  true
}

///|
/// Update the tray item's title and emit `org.kde.StatusNotifierItem::NewTitle`.
pub fn StatusNotifierItem::set_title(
  self : StatusNotifierItem,
  title : String,
) -> Unit {
  self.state.title = title
  if self.sni_reg_id != 0U {
    ignore(
      self.conn.emit_signal(
        None,
        self.object_path,
        "org.kde.StatusNotifierItem",
        "NewTitle",
      ) catch {
        _ => false
      },
    )
  }
}

///|
/// Update the tray item's freedesktop icon name and emit `NewIcon`.
pub fn StatusNotifierItem::set_icon_name(
  self : StatusNotifierItem,
  icon_name : String,
) -> Unit {
  self.state.icon_name = icon_name
  if self.sni_reg_id != 0U {
    ignore(
      self.conn.emit_signal(
        None,
        self.object_path,
        "org.kde.StatusNotifierItem",
        "NewIcon",
      ) catch {
        _ => false
      },
    )
  }
}

///|
/// Update the tray item's raw `IconPixmap` and emit `NewIcon`.
pub fn StatusNotifierItem::set_icon_pixmap(
  self : StatusNotifierItem,
  pixmap : TrayPixmap?,
) -> Unit {
  self.state.icon_pixmap = pixmap
  if self.sni_reg_id != 0U {
    ignore(
      self.conn.emit_signal(
        None,
        self.object_path,
        "org.kde.StatusNotifierItem",
        "NewIcon",
      ) catch {
        _ => false
      },
    )
  }
}

///|
/// Update the tray item's `Status` and emit `NewStatus`.
pub fn StatusNotifierItem::set_status(
  self : StatusNotifierItem,
  status : TrayStatus,
) -> Unit {
  self.state.status = status
  if self.sni_reg_id != 0U {
    ignore(
      self.conn.emit_signal(
        None,
        self.object_path,
        "org.kde.StatusNotifierItem",
        "NewStatus",
        parameters=@GLib.Variant::tuple_of([status.to_dbus_string()]),
      ) catch {
        _ => false
      },
    )
  }
}

///|
/// Update the tray item's tooltip title/body and emit `NewToolTip`.
pub fn StatusNotifierItem::set_tooltip(
  self : StatusNotifierItem,
  title : String,
  body~ : String = "",
) -> Unit {
  self.state.tooltip_title = title
  self.state.tooltip_body = body
  if self.sni_reg_id != 0U {
    ignore(
      self.conn.emit_signal(
        None,
        self.object_path,
        "org.kde.StatusNotifierItem",
        "NewToolTip",
      ) catch {
        _ => false
      },
    )
  }
}

///|
/// Replace the exported `com.canonical.dbusmenu` items, increment the menu
/// revision, and emit `com.canonical.dbusmenu::LayoutUpdated`.
pub fn StatusNotifierItem::set_menu_items(
  self : StatusNotifierItem,
  items : Array[TrayMenuItem],
) -> Unit {
  self.state.menu_items = items.copy()
  self.state.revision = self.state.revision + 1U
  if self.menu_reg_id != 0U {
    ignore(
      self.conn.emit_signal(
        None,
        self.menu_path,
        "com.canonical.dbusmenu",
        "LayoutUpdated",
        parameters=@GLib.Variant::from_tuple([
          @GLib.Variant::new_uint32(self.state.revision),
          @GLib.Variant::new_int32(0),
        ]),
      ) catch {
        _ => false
      },
    )
  }
}

///|
/// Current `com.canonical.dbusmenu` layout revision.
pub fn StatusNotifierItem::revision(self : StatusNotifierItem) -> UInt32 {
  self.state.revision
}

///|
/// D-Bus object path where `org.kde.StatusNotifierItem` is exported.
pub fn StatusNotifierItem::object_path(self : StatusNotifierItem) -> String {
  self.object_path
}

///|
/// D-Bus object path where `com.canonical.dbusmenu` is exported.
pub fn StatusNotifierItem::menu_path(self : StatusNotifierItem) -> String {
  self.menu_path
}

///|
/// Return `true` while both D-Bus objects remain exported.
pub fn StatusNotifierItem::is_exported(self : StatusNotifierItem) -> Bool {
  self.sni_reg_id != 0U && self.menu_reg_id != 0U
}

///|
/// Unregister both `org.kde.StatusNotifierItem` and `com.canonical.dbusmenu`
/// from the D-Bus connection (idempotent).
pub fn StatusNotifierItem::unregister(self : StatusNotifierItem) -> Unit {
  if self.sni_reg_id != 0U {
    ignore(self.conn.unregister_object(self.sni_reg_id))
    self.sni_reg_id = 0U
  }
  if self.menu_reg_id != 0U {
    ignore(self.conn.unregister_object(self.menu_reg_id))
    self.menu_reg_id = 0U
  }
}
