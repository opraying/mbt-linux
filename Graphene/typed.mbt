///|
/// - **Overlay**: builder-values
///
/// Hand-written idiomatic helpers for `Graphene` (never overwritten by `LinuxTools`).

///|
/// Create a `Graphene.Rect` initialized to `(x, y, width, height)` (defaults to `0`).
pub fn Rect::new(
  x? : Float = 0.0F,
  y? : Float = 0.0F,
  width? : Float = 0.0F,
  height? : Float = 0.0F,
) -> Rect {
  Rect::alloc().init_(x, y, width, height)
}
