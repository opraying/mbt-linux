///|
test "pangocairo: LNX-03 Layout extents, pixel_extents, index_to_pos with Pango.Rectangle" {
  let fm = @PangoCairo.FontMap::get_default()
  let pctx = fm.create_context()
  let layout = @Pango.Layout::new(pctx)
  layout.set_text("Hello PangoCairo", -1)
  let (_ink, logical) = layout.extents()
  assert_true(logical.width() > 0)
  let (_pix_ink, pix_logical) = layout.pixel_extents()
  assert_true(pix_logical.height() > 0)
  let pos = layout.index_to_pos(0)
  assert_true(pos.height() > 0)
}
