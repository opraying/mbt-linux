///|
/// Hand-written HarfBuzz metrics, FontConfig / PangoFc app-font registration,
/// and low-level glyph/line readback helpers for `Pango`.

///|
/// OpenType `GSUB`/`OS/2` metric tag for cap height (`'cpht'`).
pub let hb_tag_cap_height : UInt = 0x63706874U

///|
/// OpenType `OS/2` metric tag for x-height (`'xhgt'`).
pub let hb_tag_x_height : UInt = 0x78686774U

///|
/// OpenType horizontal ascender metric tag (`'hasc'`).
pub let hb_tag_horizontal_ascender : UInt = 0x68617363U

///|
/// OpenType horizontal descender metric tag (`'hdsc'`).
pub let hb_tag_horizontal_descender : UInt = 0x68647363U

///|
#borrow(font, out_val)
extern "C" fn c_pango_font_hb_metric(
  font : @LinuxRuntime.GObjectHandle,
  tag : UInt,
  out_val : FixedArray[Int],
) -> Int = "mbt_pango_font_hb_metric"

///|
#borrow(font, out_xy)
extern "C" fn c_pango_font_hb_scale(
  font : @LinuxRuntime.GObjectHandle,
  out_xy : FixedArray[Int],
) -> Unit = "mbt_pango_font_hb_scale"

///|
#borrow(path)
extern "C" fn c_pango_register_app_font_file(path : String) -> Int = "mbt_pango_register_app_font_file"

///|
#borrow(data)
extern "C" fn c_pango_register_app_font_bytes(data : Bytes) -> Int = "mbt_pango_register_app_font_bytes"

///|
#borrow(fm, path)
extern "C" fn c_pango_font_map_add_app_font_file(
  fm : @LinuxRuntime.GObjectHandle,
  path : String,
) -> Int = "mbt_pango_font_map_add_app_font_file"

///|
extern "C" fn c_pango_ft2_font_map_new() -> @LinuxRuntime.NullableHandle = "mbt_pango_ft2_font_map_new"

///|
#borrow(gs)
extern "C" fn c_pango_glyph_string_num_glyphs(
  gs : @LinuxRuntime.BoxedHandle,
) -> Int = "mbt_pango_glyph_string_num_glyphs"

///|
#borrow(gs, out5)
extern "C" fn c_pango_glyph_string_glyph_at(
  gs : @LinuxRuntime.BoxedHandle,
  index : Int,
  out5 : FixedArray[Int],
) -> Int = "mbt_pango_glyph_string_glyph_at"

///|
#borrow(gs, out1)
extern "C" fn c_pango_glyph_string_log_cluster_at(
  gs : @LinuxRuntime.BoxedHandle,
  index : Int,
  out1 : FixedArray[Int],
) -> Int = "mbt_pango_glyph_string_log_cluster_at"

///|
#borrow(gi, out5)
extern "C" fn c_pango_glyph_info_fields(
  gi : @LinuxRuntime.BoxedHandle,
  out5 : FixedArray[Int],
) -> Int = "mbt_pango_glyph_info_fields"

///|
#borrow(line)
extern "C" fn c_pango_layout_line_run_count(
  line : @LinuxRuntime.BoxedHandle,
) -> Int = "mbt_pango_layout_line_run_count"

///|
#borrow(line)
extern "C" fn c_pango_layout_line_run_at(
  line : @LinuxRuntime.BoxedHandle,
  index : Int,
) -> @LinuxRuntime.NullableHandle = "mbt_pango_layout_line_run_at"

///|
#borrow(iter)
extern "C" fn c_pango_layout_iter_get_run(
  iter : @LinuxRuntime.BoxedHandle,
) -> @LinuxRuntime.NullableHandle = "mbt_pango_layout_iter_get_run_ext"

///|
#borrow(iter)
extern "C" fn c_pango_layout_iter_get_run_readonly(
  iter : @LinuxRuntime.BoxedHandle,
) -> @LinuxRuntime.NullableHandle = "mbt_pango_layout_iter_get_run_readonly_ext"

///|
#borrow(gi)
extern "C" fn c_pango_glyph_item_glyphs(
  gi : @LinuxRuntime.BoxedHandle,
) -> @LinuxRuntime.NullableHandle = "mbt_pango_glyph_item_glyphs"

///|
#borrow(gi)
extern "C" fn c_pango_glyph_item_item(
  gi : @LinuxRuntime.BoxedHandle,
) -> @LinuxRuntime.NullableHandle = "mbt_pango_glyph_item_item"

///|
#borrow(item, out3)
extern "C" fn c_pango_item_metrics(
  item : @LinuxRuntime.BoxedHandle,
  out3 : FixedArray[Int],
) -> Int = "mbt_pango_item_metrics"

///|
#borrow(item)
extern "C" fn c_pango_item_font(
  item : @LinuxRuntime.BoxedHandle,
) -> @LinuxRuntime.NullableHandle = "mbt_pango_item_font"

///|
/// Query an OpenType font metric via HarfBuzz (`pango_font_get_hb_font` +
/// `hb_ot_metrics_get_position`). Returns `None` if the font or table lacks `tag`.
pub fn Font::hb_metric(self : Font, tag : UInt) -> Int? {
  let h = self.as_gobject()
  let out : FixedArray[Int] = [0]
  let ok = c_pango_font_hb_metric(h, tag, out)
  @LinuxRuntime.keep_alive_gobject(h)
  if ok != 0 {
    Some(out[0])
  } else {
    None
  }
}

///|
/// Query the font's OpenType cap height via HarfBuzz (`HB_OT_METRICS_TAG_CAP_HEIGHT`).
pub fn Font::hb_cap_height(self : Font) -> Int? {
  self.hb_metric(hb_tag_cap_height)
}

///|
/// Query the font's OpenType x-height via HarfBuzz (`HB_OT_METRICS_TAG_X_HEIGHT`).
pub fn Font::hb_x_height(self : Font) -> Int? {
  self.hb_metric(hb_tag_x_height)
}

///|
/// Query the HarfBuzz `(x_scale, y_scale)` of `self` (`hb_font_get_scale`).
pub fn Font::hb_scale(self : Font) -> (Int, Int) {
  let h = self.as_gobject()
  let xy : FixedArray[Int] = [0, 0]
  c_pango_font_hb_scale(h, xy)
  @LinuxRuntime.keep_alive_gobject(h)
  (xy[0], xy[1])
}

///|
/// Register a `.ttf`/`.otf` font file in-process via FontConfig (`FcConfigAppFontAddFile`),
/// refreshing the default PangoCairo font map if loaded.
pub fn register_app_font_file(path : String) -> Bool {
  let ok = c_pango_register_app_font_file(path) != 0
  @LinuxRuntime.keep_alive_string(path)
  ok
}

///|
/// Register raw font bytes (`.ttf`/`.otf`) in-process via a temporary file and
/// FontConfig (`FcConfigAppFontAddFile`).
pub fn register_app_font_bytes(data : Bytes) -> Bool {
  let ok = c_pango_register_app_font_bytes(data) != 0
  @LinuxRuntime.keep_alive_bytes(data)
  ok
}

///|
/// Register a font file with FontConfig and notify `self` if it is a `PangoFcFontMap`
/// (`pango_fc_font_map_config_changed` / `pango_fc_font_map_set_config`).
pub fn FontMap::add_app_font_file(self : FontMap, path : String) -> Bool {
  let h = self.as_gobject()
  let ok = c_pango_font_map_add_app_font_file(h, path) != 0
  @LinuxRuntime.keep_alive_gobject(h)
  @LinuxRuntime.keep_alive_string(path)
  ok
}

///|
/// Create a `PangoFT2FontMap` (via `libpangoft2-1.0.so.0` when available).
pub fn FontMap::new_ft2() -> FontMap? {
  @LinuxRuntime.adopt_gobject(c_pango_ft2_font_map_new()).map(FontMap::from_gobject)
}

///|
/// Number of glyphs in `self` (`PangoGlyphString.num_glyphs`).
pub fn GlyphString::num_glyphs(self : GlyphString) -> Int {
  let h = self.as_boxed()
  let n = c_pango_glyph_string_num_glyphs(h)
  @LinuxRuntime.keep_alive_boxed(h)
  n
}

///|
/// Read glyph `index` as `(glyph_id, width, x_offset, y_offset, is_cluster_start)`.
/// Returns `None` if `index` is out of bounds.
pub fn GlyphString::glyph_at(
  self : GlyphString,
  index : Int,
) -> (UInt, Int, Int, Int, Bool)? {
  let h = self.as_boxed()
  let out5 : FixedArray[Int] = [0, 0, 0, 0, 0]
  let ok = c_pango_glyph_string_glyph_at(h, index, out5)
  @LinuxRuntime.keep_alive_boxed(h)
  if ok != 0 {
    Some((
      out5[0].reinterpret_as_uint(),
      out5[1],
      out5[2],
      out5[3],
      out5[4] != 0,
    ))
  } else {
    None
  }
}

///|
/// Read all glyphs in `self` as `(glyph_id, width, x_offset, y_offset, is_cluster_start)`.
pub fn GlyphString::glyphs(
  self : GlyphString,
) -> Array[(UInt, Int, Int, Int, Bool)] {
  let n = self.num_glyphs()
  let out : Array[(UInt, Int, Int, Int, Bool)] = Array(capacity=n)
  for i in 0..<n {
    match self.glyph_at(i) {
      Some(g) => out.push(g)
      None => break
    }
  }
  out
}

///|
/// Read `log_clusters[index]` (byte offset into the item's text for glyph `index`).
pub fn GlyphString::log_cluster_at(self : GlyphString, index : Int) -> Int? {
  let h = self.as_boxed()
  let out1 : FixedArray[Int] = [0]
  let ok = c_pango_glyph_string_log_cluster_at(h, index, out1)
  @LinuxRuntime.keep_alive_boxed(h)
  if ok != 0 {
    Some(out1[0])
  } else {
    None
  }
}

///|
/// Read `(glyph_id, width, x_offset, y_offset, is_cluster_start)` from a `GlyphInfo`.
pub fn GlyphInfo::read(self : GlyphInfo) -> (UInt, Int, Int, Int, Bool) {
  let h = self.as_boxed()
  let out5 : FixedArray[Int] = [0, 0, 0, 0, 0]
  let _ = c_pango_glyph_info_fields(h, out5)
  @LinuxRuntime.keep_alive_boxed(h)
  (
    out5[0].reinterpret_as_uint(),
    out5[1],
    out5[2],
    out5[3],
    out5[4] != 0,
  )
}

///|
/// Collect the `GlyphItem` runs of `self` (`PangoLayoutLine.runs`).
pub fn LayoutLine::runs(self : LayoutLine) -> Array[GlyphItem] {
  let h = self.as_boxed()
  let n = c_pango_layout_line_run_count(h)
  let out : Array[GlyphItem] = Array(capacity=n)
  for i in 0..<n {
    match @LinuxRuntime.adopt_boxed(c_pango_layout_line_run_at(h, i)) {
      Some(rh) => out.push(GlyphItem::from_boxed(rh))
      None => ()
    }
  }
  @LinuxRuntime.keep_alive_boxed(h)
  out
}

///|
/// Collect all read-only `LayoutLine` objects in `self`.
pub fn Layout::lines(self : Layout) -> Array[LayoutLine] {
  let n = self.line_count()
  let out : Array[LayoutLine] = Array(capacity=n)
  for i in 0..<n {
    match self.get_line_readonly(i) {
      Some(line) => out.push(line)
      None => ()
    }
  }
  out
}

///|
/// Return a copy of the current `GlyphItem` run at `iter` (`pango_layout_iter_get_run`).
pub fn LayoutIter::run(self : LayoutIter) -> GlyphItem? {
  let h = self.as_boxed()
  let r = @LinuxRuntime.adopt_boxed(c_pango_layout_iter_get_run(h)).map(
    GlyphItem::from_boxed,
  )
  @LinuxRuntime.keep_alive_boxed(h)
  r
}

///|
/// Return a copy of the current read-only `GlyphItem` run at `iter`
/// (`pango_layout_iter_get_run_readonly`).
pub fn LayoutIter::run_readonly(self : LayoutIter) -> GlyphItem? {
  let h = self.as_boxed()
  let r = @LinuxRuntime.adopt_boxed(c_pango_layout_iter_get_run_readonly(h)).map(
    GlyphItem::from_boxed,
  )
  @LinuxRuntime.keep_alive_boxed(h)
  r
}

///|
/// Copy the `GlyphString` inside `self` (`PangoGlyphItem.glyphs`).
pub fn GlyphItem::glyphs(self : GlyphItem) -> GlyphString? {
  let h = self.as_boxed()
  let r = @LinuxRuntime.adopt_boxed(c_pango_glyph_item_glyphs(h)).map(
    GlyphString::from_boxed,
  )
  @LinuxRuntime.keep_alive_boxed(h)
  r
}

///|
/// Copy the `Item` inside `self` (`PangoGlyphItem.item`).
pub fn GlyphItem::item(self : GlyphItem) -> Item? {
  let h = self.as_boxed()
  let r = @LinuxRuntime.adopt_boxed(c_pango_glyph_item_item(h)).map(
    Item::from_boxed,
  )
  @LinuxRuntime.keep_alive_boxed(h)
  r
}

///|
/// Byte offset of `self` in the layout's text (`PangoItem.offset`).
pub fn Item::offset(self : Item) -> Int {
  let h = self.as_boxed()
  let out3 : FixedArray[Int] = [0, 0, 0]
  let _ = c_pango_item_metrics(h, out3)
  @LinuxRuntime.keep_alive_boxed(h)
  out3[0]
}

///|
/// Byte length of `self` in the layout's text (`PangoItem.length`).
pub fn Item::length(self : Item) -> Int {
  let h = self.as_boxed()
  let out3 : FixedArray[Int] = [0, 0, 0]
  let _ = c_pango_item_metrics(h, out3)
  @LinuxRuntime.keep_alive_boxed(h)
  out3[1]
}

///|
/// Number of UTF-8 characters in `self` (`PangoItem.num_chars`).
pub fn Item::num_chars(self : Item) -> Int {
  let h = self.as_boxed()
  let out3 : FixedArray[Int] = [0, 0, 0]
  let _ = c_pango_item_metrics(h, out3)
  @LinuxRuntime.keep_alive_boxed(h)
  out3[2]
}

///|
/// Font selected for `self` (`PangoItem.analysis.font`).
pub fn Item::font(self : Item) -> Font? {
  let h = self.as_boxed()
  let r = @LinuxRuntime.adopt_gobject(c_pango_item_font(h)).map(
    Font::from_gobject,
  )
  @LinuxRuntime.keep_alive_boxed(h)
  r
}
