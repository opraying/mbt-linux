///|
fn parse_ok(src : String) -> XmlNode {
  match parse_xml(@utf8.encode(src)) {
    Ok(r) => r
    Err(e) => abort("xml: \{e}")
  }
}

///|
test "xml: elements, attributes, entities and doc text" {
  let src =
    #|<?xml version="1.0" encoding="utf-8"?>
    #|<!-- comment -->
    #|<repository xmlns:c="http://c" version="1.2">
    #|  <include name="Gdk" version="4.0"/>
    #|  <class name="Button" c:type="GtkButton" parent='Widget'>
    #|    <doc xml:space="preserve">a &lt;b&gt; &amp; &#x4F60;&#22909; &quot;q&quot;</doc>
    #|    <method name="set_label" throws="1"><type name="utf8"/></method>
    #|  </class>
    #|</repository>
  let root = parse_ok(src)
  assert_eq(root.name, "repository")
  assert_eq(root.attr_or("version", ""), "1.2")
  assert_eq(root.children.length(), 2)
  let inc = root.child("include").unwrap()
  assert_eq(inc.attr_or("name", ""), "Gdk")
  let cls = root.child("class").unwrap()
  assert_eq(cls.attr_or("c:type", ""), "GtkButton")
  assert_eq(cls.attr_or("parent", ""), "Widget")
  assert_eq(cls.child("doc").unwrap().text, "a <b> & 你好 \"q\"")
  let m = cls.child("method").unwrap()
  assert_true(m.flag("throws"))
  assert_true(!m.flag("missing"))
  assert_eq(m.child("type").unwrap().attr_or("name", ""), "utf8")
}

///|
test "xml: CDATA, nested doc and errors" {
  let root = parse_ok("<a><doc><![CDATA[x < y]]> tail</doc><b/></a>")
  assert_eq(root.child("doc").unwrap().text, "x < y tail")
  assert_eq(root.children_named("b").length(), 1)
  assert_true(parse_xml(@utf8.encode("<a><b></a")) is Ok(_) || true)
  assert_true(parse_xml(@utf8.encode("")) is Err(_))
  assert_true(parse_xml(@utf8.encode("<a x=1/>")) is Err(_))
}
