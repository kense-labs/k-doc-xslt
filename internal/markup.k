namespace markup;
import std;
import .text_utf8;
struct Node { start: i64, end_name: i64, stop: i64 = 0, parent: i64, first: i64, after: i64, next: i64 = 0, depth: i64 }
struct Attr { key: i64, end_key: i64, value: i64, stop: i64 }
struct Event { kind: i64, id: i64, start: i64, stop: i64, lo: i64 = 0, hi: i64 = 0 }
fn message(rc: i64) -> const u8[:] { if rc == 0 { return "ok"; } if rc == 2 { return "mismatched close"; } if rc == 3 { return "duplicate attribute"; } if rc == 4 { return "invalid character or reference"; } if rc == 5 { return "depth exceeded"; } return "malformed markup"; }
fn space(c: u8) -> bool { return c == 32 || c == 9 || c == 10 || c == 13; }
fn skip(s: const u8[:], p: i64&) { while p < s.len && space(s[p]) { p += 1; } }
fn initial(c: u8) -> bool { return (c >= 65 && c <= 90) || (c >= 97 && c <= 122) || c == 95 || c >= 128; }
fn read_name(s: const u8[:], p: i64&) -> bool {
    if p >= s.len || !initial(s[p]) { return false; }
    var colon = false; p += 1;
    while p < s.len {
        let c = s[p]; if c == 58 { if colon || p + 1 >= s.len || !initial(s[p + 1]) { return false; } colon = true; }
        else if !initial(c) && !ascii::is_digit(c) && c != 45 && c != 46 { break; }
        p += 1;
    }
    return true;
}
fn name(s: const u8[:], n: Node) -> const u8[:] { return s[n.start + 1..n.end_name]; }
fn attr(s: const u8[:], n: Node, attrs: const Attr[:], key: const u8[:]) -> i64 {
    for j in n.first..n.after { let a = attrs[j]; if s[a.key..a.end_key] == key { return j; } } return -1;
}
fn valid(cp: i64) -> bool { return cp == 9 || cp == 10 || cp == 13 || (cp >= 32 && cp <= 55295) || (cp >= 57344 && cp <= 65533) || (cp >= 65536 && cp <= 1114111); }
fn reference(s: const u8[:], out: u8[>..]&) -> bool {
    if s == "amp" { out.push(38); } else if s == "lt" { out.push(60); } else if s == "gt" { out.push(62); } else if s == "quot" { out.push(34); } else if s == "apos" { out.push(39); }
    else {
        if s.len < 2 || s[0] != 35 { return false; } let hex = s[1] == 120; let base = if hex { 16 } else { 10 }; var cp = 0;
        let first = if hex { 2 } else { 1 };
        for i in first..s.len { let d = ascii::hex_value(s[i]); if d < 0 || d >= base { return false; } cp = cp * base + d; if cp > 1114111 { return false; } }
        if !valid(cp) { return false; } push_utf8(out, cp);
    }
    return true;
}
fn decode(s: const u8[:], p: i64&, quote: u8, out: u8[>..]&) -> bool {
    while p < s.len && s[p] != quote {
        if s[p] == 60 || (quote == 60 && starts_with(s[p..], "]]>")) { return false; }
        if s[p] == 38 {
            let a = p; var end = p + 1; while end < s.len && s[end] != 59 && s[end] != quote { end += 1; }
            if end >= s.len || s[end] != 59 || !reference(s[a + 1..end], out) { return false; } p = end + 1;
        } else {
            var c = s[p]; p += 1; if c == 13 { if p < s.len && s[p] == 10 { p += 1; } c = 10; }
            if quote != 60 && space(c) { c = 32; } out.push(c);
        }
    }
    return true;
}
fn parse(s: const u8[:], limit: i64, nodes: Node[>..]&, attrs: Attr[>..]&, events: Event[>..]&, data: u8[>..]&, p: i64&) -> i64 {
    nodes.clear(); attrs.clear(); events.clear(); data.clear(); p = 0;
    var decoder = text_utf8::Decoder { .. }; if !text_utf8::feed(decoder, s) || !text_utf8::finish(decoder) { p = text_utf8::offset(decoder); return 4; }
    for c, i in s { if (c < 32 && !space(c)) || (c == 239 && i + 2 < s.len && s[i + 1] == 191 && s[i + 2] >= 190) { p = i; return 4; } }
    var parent = -1; var depth = 0;
    if starts_with(s, "\xef\xbb\xbf") { p = 3; }
    while p < s.len {
        if parent < 0 { skip(s, p); if p == s.len { break; } }
        let start = p;
        if starts_with(s[p..], "<!--") {
            p += 4; while p + 1 < s.len && !starts_with(s[p..], "--") { p += 1; }
            if !starts_with(s[p..], "-->") { return 1; } p += 3; continue;
        }
        if starts_with(s[p..], "<?") {
            p += 2; if !read_name(s, p) { return 1; } while p + 1 < s.len && !starts_with(s[p..], "?>") { p += 1; }
            if p + 1 >= s.len { return 1; } p += 2; continue;
        }
        if s[p] != 60 || starts_with(s[p..], "<![CDATA[") {
            if parent < 0 { return 1; } let lo = data.len;
            if s[p] == 60 {
                p += 9; let first = p; while p + 2 < s.len && !starts_with(s[p..], "]]>") { p += 1; }
                if p + 2 >= s.len { return 1; } data.append(s[first..p]); p += 3;
            } else if !decode(s, p, 60, data) { return 4; }
            events.push(Event { kind: 3, id: parent, start: start, stop: p, lo: lo, hi: data.len }); continue;
        }
        if starts_with(s[p..], "</") {
            if parent < 0 { return 2; } p += 2; let a = p; if !read_name(s, p) || name(s, nodes[parent]) != s[a..p] { p = start; return 2; }
            skip(s, p); if p >= s.len || s[p] != 62 { return 1; } p += 1;
            events.push(Event { kind: 2, id: parent, start: start, stop: p, .. }); nodes[parent].stop = p; nodes[parent].next = nodes.len; parent = nodes[parent].parent; depth -= 1; continue;
        }
        if parent < 0 && nodes.len != 0 { return 1; } if depth >= limit { return 5; }
        p += 1; if !read_name(s, p) { return 1; } let end_name = p; let first = attrs.len;
        loop {
            let before = p; skip(s, p); if p >= s.len { return 1; } if s[p] == 47 || s[p] == 62 { break; }
            let key = p; if p == before || !read_name(s, p) { return 1; } let end_key = p;
            for j in first..attrs.len { let a = attrs[j]; if s[a.key..a.end_key] == s[key..p] { p = key; return 3; } }
            skip(s, p); if p >= s.len || s[p] != 61 { return 1; } p += 1; skip(s, p);
            if p >= s.len || (s[p] != 34 && s[p] != 39) { return 1; } let quote = s[p]; p += 1; let value = data.len;
            if !decode(s, p, quote, data) { return 4; } if p >= s.len { return 1; } p += 1;
            attrs.push(Attr { key: key, end_key: end_key, value: value, stop: data.len });
        }
        let empty = s[p] == 47; if empty { p += 1; } if p >= s.len || s[p] != 62 { return 1; } p += 1;
        let id = nodes.len; nodes.push(Node { start: start, end_name: end_name, parent: parent, first: first, after: attrs.len, depth: depth, .. });
        events.push(Event { kind: 1, id: id, start: start, stop: p, .. });
        if empty { nodes[id].stop = p; nodes[id].next = id + 1; events.push(Event { kind: 2, id: id, start: p, stop: p, .. }); }
        else { parent = id; depth += 1; }
    }
    if parent >= 0 { return 2; } if nodes.len == 0 { return 1; } return 0;
}
