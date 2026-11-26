///|
/// - **Overlay**: c-procedural
///
/// Hand-written HarfBuzz metrics, FontConfig / PangoFc app-font registration,
/// and low-level glyph/line readback helpers for `Pango`.

///|
/// OpenType `GSUB`/`OS/2` metric tag for cap height (`'cpht'`).
pub let hb_tag_cap_height : UInt32 = 0x63706874U

///|
/// OpenType `OS/2` metric tag for x-height (`'xhgt'`).
pub let hb_tag_x_height : UInt32 = 0x78686774U

///|
/// OpenType horizontal ascender metric tag (`'hasc'`).
pub let hb_tag_horizontal_ascender : UInt32 = 0x68617363U

///|
/// OpenType horizontal descender metric tag (`'hdsc'`).
pub let hb_tag_horizontal_descender : UInt32 = 0x68647363U

///|
#borrow(font, out_val)
extern "C" fn c_pango_font_hb_metric(
  font : @LinuxRuntime.GObjectHandle,
  tag : UInt32,
  out_val : FixedArray[Int32],
) -> Int32 = "mbt_pango_font_hb_metric"

///|
#borrow(font, out_xy)
extern "C" fn c_pango_font_hb_scale(
  font : @LinuxRuntime.GObjectHandle,
  out_xy : FixedArray[Int32],
) -> Unit = "mbt_pango_font_hb_scale"

///|
#borrow(path)
extern "C" fn c_pango_register_app_font_file(path : String) -> Int32 = "mbt_pango_register_app_font_file"

///|
#borrow(data)
extern "C" fn c_pango_register_app_font_bytes(data : Bytes) -> Int32 = "mbt_pango_register_app_font_bytes"

///|
#borrow(fm, path)
extern "C" fn c_pango_font_map_add_app_font_file(
  fm : @LinuxRuntime.GObjectHandle,
  path : String,
) -> Int32 = "mbt_pango_font_map_add_app_font_file"

///|
extern "C" fn c_pango_ft2_font_map_new() -> @LinuxRuntime.NullableHandle = "mbt_pango_ft2_font_map_new"

///|
#borrow(gs)
extern "C" fn c_pango_glyph_string_num_glyphs(
  gs : @LinuxRuntime.BoxedHandle,
) -> Int32 = "mbt_pango_glyph_string_num_glyphs"

///|
#borrow(gs, out5)
extern "C" fn c_pango_glyph_string_glyph_at(
  gs : @LinuxRuntime.BoxedHandle,
  index : Int32,
  out5 : FixedArray[Int32],
) -> Int32 = "mbt_pango_glyph_string_glyph_at"

///|
#borrow(gs, out1)
extern "C" fn c_pango_glyph_string_log_cluster_at(
  gs : @LinuxRuntime.BoxedHandle,
  index : Int32,
  out1 : FixedArray[Int32],
) -> Int32 = "mbt_pango_glyph_string_log_cluster_at"

///|
#borrow(gi, out5)
extern "C" fn c_pango_glyph_info_fields(
  gi : @LinuxRuntime.BoxedHandle,
  out5 : FixedArray[Int32],
) -> Int32 = "mbt_pango_glyph_info_fields"

///|
#borrow(line)
extern "C" fn c_pango_layout_line_run_count(
  line : @LinuxRuntime.BoxedHandle,
) -> Int32 = "mbt_pango_layout_line_run_count"

///|
#borrow(line)
extern "C" fn c_pango_layout_line_run_at(
  line : @LinuxRuntime.BoxedHandle,
  index : Int32,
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
  out3 : FixedArray[Int32],
) -> Int32 = "mbt_pango_item_metrics"

///|
#borrow(item)
extern "C" fn c_pango_item_font(
  item : @LinuxRuntime.BoxedHandle,
) -> @LinuxRuntime.NullableHandle = "mbt_pango_item_font"

///|
#borrow(layout, out4, out_lines)
extern "C" fn c_pango_layout_measure_metrics(
  layout : @LinuxRuntime.GObjectHandle,
  out4 : FixedArray[Double],
  out_lines : FixedArray[Int32],
) -> Int32 = "mbt_pango_layout_measure_metrics"

///|
#borrow(layout)
extern "C" fn c_pango_layout_measure_lines_bytes(
  layout : @LinuxRuntime.GObjectHandle,
) -> Bytes = "mbt_pango_layout_measure_lines_bytes"

///|
#borrow(ctx, text, font, out4, out_lines)
extern "C" fn c_pango_context_measure_text(
  ctx : @LinuxRuntime.GObjectHandle,
  text : String,
  font : @LinuxRuntime.BoxedHandle,
  max_width_px : Double,
  wrap_mode : Int32,
  out4 : FixedArray[Double],
  out_lines : FixedArray[Int32],
) -> Int32 = "mbt_pango_context_measure_text"

///|
#borrow(ctx, texts, font, out4n, out_lines_n)
extern "C" fn c_pango_context_measure_text_batch(
  ctx : @LinuxRuntime.GObjectHandle,
  texts : FixedArray[String],
  font : @LinuxRuntime.BoxedHandle,
  max_width_px : Double,
  wrap_mode : Int32,
  out4n : FixedArray[Double],
  out_lines_n : FixedArray[Int32],
  count : Int32,
) -> Int32 = "mbt_pango_context_measure_text_batch"

///|
extern "C" fn c_pango_parallel_thread_count() -> Int32 = "mbt_pango_parallel_thread_count"

///|
#borrow(ctx, texts, font, out4n, out_lines_n)
extern "C" fn c_pango_measure_text_batch_parallel(
  ctx : @LinuxRuntime.GObjectHandle,
  texts : FixedArray[String],
  font : @LinuxRuntime.BoxedHandle,
  max_width_px : Double,
  wrap_mode : Int32,
  num_threads : Int32,
  dpi : Double,
  out4n : FixedArray[Double],
  out_lines_n : FixedArray[Int32],
  count : Int32,
) -> Int32 = "mbt_pango_measure_text_batch_parallel"

///|
/// Query an OpenType font metric via HarfBuzz (`pango_font_get_hb_font` +
/// `hb_ot_metrics_get_position`). Returns `None` if the font or table lacks `tag`.
pub fn Font::hb_metric(self : Font, tag : UInt32) -> Int32? {
  let h = self.as_gobject()
  let out : FixedArray[Int32] = [0]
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
pub fn Font::hb_cap_height(self : Font) -> Int32? {
  self.hb_metric(hb_tag_cap_height)
}

///|
/// Query the font's OpenType x-height via HarfBuzz (`HB_OT_METRICS_TAG_X_HEIGHT`).
pub fn Font::hb_x_height(self : Font) -> Int32? {
  self.hb_metric(hb_tag_x_height)
}

///|
/// Query the HarfBuzz `(x_scale, y_scale)` of `self` (`hb_font_get_scale`).
pub fn Font::hb_scale(self : Font) -> (Int32, Int32) {
  let h = self.as_gobject()
  let xy : FixedArray[Int32] = [0, 0]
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
  @LinuxRuntime.adopt_gobject(c_pango_ft2_font_map_new()).map(
    FontMap::from_gobject,
  )
}

///|
/// Number of glyphs in `self` (`PangoGlyphString.num_glyphs`).
pub fn GlyphString::num_glyphs(self : GlyphString) -> Int32 {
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
  index : Int32,
) -> (UInt32, Int32, Int32, Int32, Bool)? {
  let h = self.as_boxed()
  let out5 : FixedArray[Int32] = [0, 0, 0, 0, 0]
  let ok = c_pango_glyph_string_glyph_at(h, index, out5)
  @LinuxRuntime.keep_alive_boxed(h)
  if ok != 0 {
    Some(
      (out5[0].reinterpret_as_uint(), out5[1], out5[2], out5[3], out5[4] != 0),
    )
  } else {
    None
  }
}

///|
/// Read all glyphs in `self` as `(glyph_id, width, x_offset, y_offset, is_cluster_start)`.
pub fn GlyphString::glyphs(
  self : GlyphString,
) -> Array[(UInt32, Int32, Int32, Int32, Bool)] {
  let n = self.num_glyphs()
  let out : Array[(UInt32, Int32, Int32, Int32, Bool)] = Array(capacity=n)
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
pub fn GlyphString::log_cluster_at(self : GlyphString, index : Int32) -> Int32? {
  let h = self.as_boxed()
  let out1 : FixedArray[Int32] = [0]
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
pub fn GlyphInfo::read(self : GlyphInfo) -> (UInt32, Int32, Int32, Int32, Bool) {
  let h = self.as_boxed()
  let out5 : FixedArray[Int32] = [0, 0, 0, 0, 0]
  let _ = c_pango_glyph_info_fields(h, out5)
  @LinuxRuntime.keep_alive_boxed(h)
  (out5[0].reinterpret_as_uint(), out5[1], out5[2], out5[3], out5[4] != 0)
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
pub fn Item::offset(self : Item) -> Int32 {
  let h = self.as_boxed()
  let out3 : FixedArray[Int32] = [0, 0, 0]
  let _ = c_pango_item_metrics(h, out3)
  @LinuxRuntime.keep_alive_boxed(h)
  out3[0]
}

///|
/// Byte length of `self` in the layout's text (`PangoItem.length`).
pub fn Item::length(self : Item) -> Int32 {
  let h = self.as_boxed()
  let out3 : FixedArray[Int32] = [0, 0, 0]
  let _ = c_pango_item_metrics(h, out3)
  @LinuxRuntime.keep_alive_boxed(h)
  out3[1]
}

///|
/// Number of UTF-8 characters in `self` (`PangoItem.num_chars`).
pub fn Item::num_chars(self : Item) -> Int32 {
  let h = self.as_boxed()
  let out3 : FixedArray[Int32] = [0, 0, 0]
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

///|
/// Summary text layout metrics in pixels (`Pango` units / `1024.0`).
#derive(Eq, Debug)
pub(all) struct TextMetrics {
  width : Double
  height : Double
  ascent : Double
  descent : Double
  line_count : Int32
}

///|
pub extend TextMetrics with Eq::{equal, not_equal}

///|
pub extend TextMetrics with @debug.Debug::{to_repr}

///|
/// Per-line layout metrics in pixels (`Pango` units / `1024.0`) plus UTF-8 byte
/// slice `[start_index, start_index + length)`.
#derive(Eq, Debug)
pub(all) struct LineMetrics {
  width : Double
  height : Double
  ascent : Double
  descent : Double
  start_index : Int32
  length : Int32
}

///|
pub extend LineMetrics with Eq::{equal, not_equal}

///|
pub extend LineMetrics with @debug.Debug::{to_repr}

///|
fn read_u32_le(b : Bytes, off : Int32) -> UInt32 {
  b[off].to_uint() |
  (b[off + 1].to_uint() << 8) |
  (b[off + 2].to_uint() << 16) |
  (b[off + 3].to_uint() << 24)
}

///|
fn read_f64_le(b : Bytes, off : Int32) -> Double {
  let lo = read_u32_le(b, off).to_uint64()
  let hi = read_u32_le(b, off + 4).to_uint64()
  (lo | (hi << 32)).reinterpret_as_double()
}

///|
/// Measure `(width, height, ascent, descent)` in pixels for `self` in 1 FFI hop
/// without allocating `Pango.Rectangle` or `Pango.LayoutLine` wrappers.
pub fn Layout::measure_metrics(
  self : Layout,
) -> (Double, Double, Double, Double) {
  let h = self.as_gobject()
  let out4 : FixedArray[Double] = [0.0, 0.0, 0.0, 0.0]
  let out_lines : FixedArray[Int32] = [0]
  let _ = c_pango_layout_measure_metrics(h, out4, out_lines)
  @LinuxRuntime.keep_alive_gobject(h)
  (out4[0], out4[1], out4[2], out4[3])
}

///|
/// Measure full `TextMetrics` (`width`, `height`, `ascent`, `descent`, `line_count`)
/// in pixels for `self` in 1 FFI hop.
pub fn Layout::measure_text_metrics(self : Layout) -> TextMetrics {
  let h = self.as_gobject()
  let out4 : FixedArray[Double] = [0.0, 0.0, 0.0, 0.0]
  let out_lines : FixedArray[Int32] = [0]
  let _ = c_pango_layout_measure_metrics(h, out4, out_lines)
  @LinuxRuntime.keep_alive_gobject(h)
  {
    width: out4[0],
    height: out4[1],
    ascent: out4[2],
    descent: out4[3],
    line_count: out_lines[0],
  }
}

///|
/// Measure every line in `self` in 1 FFI hop, returning `Array[LineMetrics]`
/// without allocating per-line `LayoutLine` or `Rectangle` MoonBit wrappers.
pub fn Layout::measure_lines(self : Layout) -> Array[LineMetrics] {
  let h = self.as_gobject()
  let raw = c_pango_layout_measure_lines_bytes(h)
  @LinuxRuntime.keep_alive_gobject(h)
  let n = raw.length() / 40
  let out : Array[LineMetrics] = Array(capacity=n)
  for i in 0..<n {
    let base = i * 40
    out.push({
      width: read_f64_le(raw, base),
      height: read_f64_le(raw, base + 8),
      ascent: read_f64_le(raw, base + 16),
      descent: read_f64_le(raw, base + 24),
      start_index: read_u32_le(raw, base + 32).reinterpret_as_int(),
      length: read_u32_le(raw, base + 36).reinterpret_as_int(),
    })
  }
  out
}

///|
/// Measure a single string's `(width, height, ascent, descent)` in pixels using
/// `self` in 1 FFI hop (creates and frees a transient `PangoLayout` entirely in C).
pub fn Context::measure_text(
  self : Context,
  text : String,
  font? : FontDescription,
  max_width~ : Double = -1.0,
  wrap~ : WrapMode = WrapMode::WordChar,
) -> (Double, Double, Double, Double) {
  let m = self.measure_text_metrics(text, font?, max_width~, wrap~)
  (m.width, m.height, m.ascent, m.descent)
}

///|
/// Measure a single string's `TextMetrics` in pixels using `self` in 1 FFI hop.
pub fn Context::measure_text_metrics(
  self : Context,
  text : String,
  font? : FontDescription,
  max_width~ : Double = -1.0,
  wrap~ : WrapMode = WrapMode::WordChar,
) -> TextMetrics {
  let ch = self.as_gobject()
  let fh = @LinuxRuntime.boxed_or_none(font.map(fn(f) { f.as_boxed() }))
  let out4 : FixedArray[Double] = [0.0, 0.0, 0.0, 0.0]
  let out_lines : FixedArray[Int32] = [0]
  let _ = c_pango_context_measure_text(
    ch,
    text,
    fh,
    max_width,
    wrap.to_raw(),
    out4,
    out_lines,
  )
  @LinuxRuntime.keep_alive_gobject(ch)
  @LinuxRuntime.keep_alive_boxed(fh)
  @LinuxRuntime.keep_alive_string(text)
  {
    width: out4[0],
    height: out4[1],
    ascent: out4[2],
    descent: out4[3],
    line_count: out_lines[0],
  }
}

///|
/// Measure a batch of strings in **1 FFI hop**, reusing a single `PangoLayout`
/// in C with zero per-string or per-line MoonBit wrapper allocations.
pub fn Context::measure_text_batch(
  self : Context,
  texts : ArrayView[String],
  font? : FontDescription,
  max_width~ : Double = -1.0,
  wrap~ : WrapMode = WrapMode::WordChar,
) -> Array[TextMetrics] {
  let n = texts.length()
  if n == 0 {
    return []
  }
  let ch = self.as_gobject()
  let fh = @LinuxRuntime.boxed_or_none(font.map(fn(f) { f.as_boxed() }))
  let arr = FixedArray::makei(n, fn(i) { texts[i] })
  let out4n = FixedArray::make(n * 4, 0.0)
  let out_lines = FixedArray::make(n, 0)
  let measured = c_pango_context_measure_text_batch(
    ch,
    arr,
    fh,
    max_width,
    wrap.to_raw(),
    out4n,
    out_lines,
    n,
  )
  @LinuxRuntime.keep_alive_gobject(ch)
  @LinuxRuntime.keep_alive_boxed(fh)
  let out : Array[TextMetrics] = Array(capacity=measured)
  for i in 0..<measured {
    let base = i * 4
    out.push({
      width: out4n[base],
      height: out4n[base + 1],
      ascent: out4n[base + 2],
      descent: out4n[base + 3],
      line_count: out_lines[i],
    })
  }
  out
}

///|
/// Default worker thread count used by the Scoped-GIL parallel Pango shaper
/// (`min(CPU cores, 8)`, at least `1`).
pub fn parallel_shaper_thread_count() -> Int32 {
  c_pango_parallel_thread_count()
}

///|
/// Measure a batch of strings in parallel across worker threads under MoonBit
/// Scoped-GIL release, using per-worker-thread `PangoFontMap`/`PangoContext`/
/// `PangoLayout` instances (never sharing Pango objects across threads).
///
/// Pass `threads=0` (default) to auto-select `parallel_shaper_thread_count()`.
pub fn pango_measure_text_batch_parallel(
  texts : ArrayView[String],
  font? : FontDescription,
  max_width~ : Double = -1.0,
  wrap~ : WrapMode = WrapMode::WordChar,
  threads~ : Int32 = 0,
  dpi~ : Double = 96.0,
) -> Array[TextMetrics] {
  let n = texts.length()
  if n == 0 {
    return []
  }
  let null_ctx = @LinuxRuntime.gobject_or_none(None)
  let fh = @LinuxRuntime.boxed_or_none(font.map(fn(f) { f.as_boxed() }))
  let arr = FixedArray::makei(n, fn(i) { texts[i] })
  let out4n = FixedArray::make(n * 4, 0.0)
  let out_lines = FixedArray::make(n, 0)
  let measured = c_pango_measure_text_batch_parallel(
    null_ctx,
    arr,
    fh,
    max_width,
    wrap.to_raw(),
    threads,
    dpi,
    out4n,
    out_lines,
    n,
  )
  @LinuxRuntime.keep_alive_gobject(null_ctx)
  @LinuxRuntime.keep_alive_boxed(fh)
  let out : Array[TextMetrics] = Array(capacity=measured)
  for i in 0..<measured {
    let base = i * 4
    out.push({
      width: out4n[base],
      height: out4n[base + 1],
      ascent: out4n[base + 2],
      descent: out4n[base + 3],
      line_count: out_lines[i],
    })
  }
  out
}

///|
/// Measure a batch of strings in parallel across worker threads under MoonBit
/// Scoped-GIL release, matching `self`'s font-map backend (`PangoCairoFontMap`
/// or `PangoFT2FontMap`), DPI resolution, and default `FontDescription` while
/// keeping a separate `PangoFontMap`/`PangoContext`/`PangoLayout` per worker.
pub fn Context::measure_text_batch_parallel(
  self : Context,
  texts : ArrayView[String],
  font? : FontDescription,
  max_width~ : Double = -1.0,
  wrap~ : WrapMode = WrapMode::WordChar,
  threads~ : Int32 = 0,
) -> Array[TextMetrics] {
  let n = texts.length()
  if n == 0 {
    return []
  }
  let ch = self.as_gobject()
  let fh = @LinuxRuntime.boxed_or_none(font.map(fn(f) { f.as_boxed() }))
  let arr = FixedArray::makei(n, fn(i) { texts[i] })
  let out4n = FixedArray::make(n * 4, 0.0)
  let out_lines = FixedArray::make(n, 0)
  let measured = c_pango_measure_text_batch_parallel(
    ch,
    arr,
    fh,
    max_width,
    wrap.to_raw(),
    threads,
    96.0,
    out4n,
    out_lines,
    n,
  )
  @LinuxRuntime.keep_alive_gobject(ch)
  @LinuxRuntime.keep_alive_boxed(fh)
  let out : Array[TextMetrics] = Array(capacity=measured)
  for i in 0..<measured {
    let base = i * 4
    out.push({
      width: out4n[base],
      height: out4n[base + 1],
      ascent: out4n[base + 2],
      descent: out4n[base + 3],
      line_count: out_lines[i],
    })
  }
  out
}
