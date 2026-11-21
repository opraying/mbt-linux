///|
/// Minimal XML reader for GIR files (XML 1.0 subset: elements, attributes,
/// text, comments, CDATA, processing instructions, entities). Namespace
/// prefixes stay part of the name (`c:type`, `glib:get-type`). Only the text
/// of `doc` elements is kept: nothing else in a GIR carries text we use.
pub struct XmlNode {
  name : String
  attrs : Array[(String, String)]
  children : Array[XmlNode]
  mut text : String
}

///|
fn XmlNode::new(name : String) -> XmlNode {
  { name, attrs: [], children: [], text: "" }
}

///|
pub fn XmlNode::attr(self : XmlNode, key : String) -> String? {
  for kv in self.attrs {
    if kv.0 == key {
      return Some(kv.1)
    }
  }
  None
}

///|
pub fn XmlNode::attr_or(self : XmlNode, key : String, fallback : String) -> String {
  match self.attr(key) {
    Some(v) => v
    None => fallback
  }
}

///|
pub fn XmlNode::flag(self : XmlNode, key : String) -> Bool {
  match self.attr(key) {
    Some(v) => v == "1" || v == "true"
    None => false
  }
}

///|
pub fn XmlNode::child(self : XmlNode, name : String) -> XmlNode? {
  for c in self.children {
    if c.name == name {
      return Some(c)
    }
  }
  None
}

///|
pub fn XmlNode::children_named(self : XmlNode, name : String) -> Array[XmlNode] {
  let out : Array[XmlNode] = []
  for c in self.children {
    if c.name == name {
      out.push(c)
    }
  }
  out
}

///|
fn is_xml_space(c : Int) -> Bool {
  c == 32 || c == 9 || c == 10 || c == 13
}

///|
fn find_seq(b : Bytes, from : Int, pat : Bytes) -> Int {
  let n = b.length()
  let m = pat.length()
  let mut i = from
  while i + m <= n {
    let mut ok = true
    let mut k = 0
    while k < m {
      if b[i + k] != pat[k] {
        ok = false
        break
      }
      k += 1
    }
    if ok {
      return i
    }
    i += 1
  }
  -1
}

///|
fn starts_with_at(b : Bytes, at : Int, pat : Bytes) -> Bool {
  if at + pat.length() > b.length() {
    return false
  }
  let mut k = 0
  while k < pat.length() {
    if b[at + k] != pat[k] {
      return false
    }
    k += 1
  }
  true
}

///|
fn captures_text(name : String) -> Bool {
  name == "doc" || name == "doc-deprecated"
}

///|
/// Parse `b` (UTF-8). The single root element is returned.
pub fn parse_xml(b : Bytes) -> Result[XmlNode, String] {
  let n = b.length()
  let stack : Array[XmlNode] = []
  let mut root : XmlNode? = None
  let mut i = 0
  while i < n {
    if b[i].to_int() == 60 {
      // '<'
      if i + 1 >= n {
        return Err("unexpected end of input")
      }
      let c1 = b[i + 1].to_int()
      if c1 == 63 {
        // <? ... ?>
        let e = find_seq(b, i + 2, b"?>")
        if e < 0 {
          return Err("unterminated processing instruction")
        }
        i = e + 2
      } else if starts_with_at(b, i, b"<!--") {
        let e = find_seq(b, i + 4, b"-->")
        if e < 0 {
          return Err("unterminated comment")
        }
        i = e + 3
      } else if starts_with_at(b, i, b"<![CDATA[") {
        let e = find_seq(b, i + 9, b"]]>")
        if e < 0 {
          return Err("unterminated CDATA")
        }
        if stack.length() > 0 {
          let top = stack[stack.length() - 1]
          if captures_text(top.name) {
            top.text = top.text + bytes_slice(b, i + 9, e, false)
          }
        }
        i = e + 3
      } else if c1 == 33 {
        // <!DOCTYPE ...>
        let mut j = i + 2
        while j < n && b[j].to_int() != 62 {
          j += 1
        }
        i = j + 1
      } else if c1 == 47 {
        // </name>
        let mut j = i + 2
        while j < n && b[j].to_int() != 62 {
          j += 1
        }
        if stack.length() == 0 {
          return Err("unbalanced closing tag")
        }
        ignore(stack.pop())
        i = j + 1
      } else {
        // <name attr="v" ... [/]>
        let mut j = i + 1
        let name_start = j
        while j < n {
          let c = b[j].to_int()
          if is_xml_space(c) || c == 47 || c == 62 {
            break
          }
          j += 1
        }
        let node = XmlNode::new(bytes_slice(b, name_start, j, false))
        let mut self_close = false
        while j < n {
          while j < n && is_xml_space(b[j].to_int()) {
            j += 1
          }
          if j >= n {
            return Err("unterminated start tag")
          }
          let c = b[j].to_int()
          if c == 62 {
            j += 1
            break
          }
          if c == 47 {
            self_close = true
            j += 1
            while j < n && b[j].to_int() != 62 {
              j += 1
            }
            j += 1
            break
          }
          let key_start = j
          while j < n {
            let k = b[j].to_int()
            if k == 61 || is_xml_space(k) || k == 62 || k == 47 {
              break
            }
            j += 1
          }
          let key = bytes_slice(b, key_start, j, false)
          while j < n && is_xml_space(b[j].to_int()) {
            j += 1
          }
          if j < n && b[j].to_int() == 61 {
            j += 1
            while j < n && is_xml_space(b[j].to_int()) {
              j += 1
            }
            if j >= n {
              return Err("unterminated attribute")
            }
            let q = b[j].to_int()
            if q != 34 && q != 39 {
              return Err("unquoted attribute value for \{key}")
            }
            j += 1
            let vs = j
            let mut amp = false
            while j < n && b[j].to_int() != q {
              if b[j].to_int() == 38 {
                amp = true
              }
              j += 1
            }
            node.attrs.push((key, bytes_slice(b, vs, j, amp)))
            j += 1
          } else {
            node.attrs.push((key, ""))
          }
        }
        if stack.length() > 0 {
          stack[stack.length() - 1].children.push(node)
        } else if root is None {
          root = Some(node)
        } else {
          return Err("multiple root elements")
        }
        if !self_close {
          stack.push(node)
        }
        i = j
      }
    } else {
      // character data
      let mut j = i
      let mut amp = false
      while j < n && b[j].to_int() != 60 {
        if b[j].to_int() == 38 {
          amp = true
        }
        j += 1
      }
      if stack.length() > 0 {
        let top = stack[stack.length() - 1]
        if captures_text(top.name) {
          top.text = top.text + bytes_slice(b, i, j, amp)
        }
      }
      i = j
    }
  }
  match root {
    Some(r) => Ok(r)
    None => Err("no root element")
  }
}
