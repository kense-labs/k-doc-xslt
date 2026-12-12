namespace doc_xslt;
import std;
import .internal.markup;
import .internal.ns;
struct Op { code: i64, lo: i64, hi: i64, back: i64 = 0 }
fn xslt_diagnostic(rc: i64) -> const u8[:] { if rc == 9 { return "unsupported stylesheet"; } if rc == 10 { return "unsupported source namespace"; } if rc == 11 { return "output limit"; } return markup::message(rc); }
fn simple(s: const u8[:]) -> bool { var p = 0; return markup::read_name(s, p) && p == s.len && ns::local(s) == s; }
fn path(s: const u8[:], looping: bool, inside: bool) -> bool {
    if s.len == 0 { return false; }
    if looping { if inside || s[0] != 47 { return false; } let a, b, ok = split_once(s[1..], "/"); return ok && simple(a) && simple(b); }
    if s == "." { return true; }
    if inside { return if s[0] == 64 { simple(s[1..]) } else { simple(s) }; }
    if s[0] != 47 { return false; } let a, b, ok = split_once(s[1..], "/"); return simple(a) && (!ok || simple(b));
}
fn compile(x: const u8[:], limit: i64, ops: Op[>..]&, pool: u8[>..]&, off: i64&) -> i64 {
    var nsx: markup::Node[>..] = []; var attrs: markup::Attr[>..] = []; var events: markup::Event[>..] = [];
    let rc = markup::parse(x, limit, nsx, attrs, events, pool, off); if rc != 0 { return rc; }
    if ns::validate(x, nsx, attrs, pool, off) != 0 { return 9; }
    if nsx.len < 2 { return 9; } var codes: i64[>..] = []; var loop_at = -1;
    for e in events {
        off = e.start; let n = nsx[e.id]; let q = markup::name(x, n);
        if e.kind == 3 {
            if codes[e.id] == 5 || trim(pool[e.lo..e.hi]).len > 0 {
                if codes[e.id] == 1 || codes[e.id] == 4 { return 9; } ops.push(Op { code: 5, lo: e.lo, hi: e.hi, .. });
            }
            continue;
        }
        if e.kind == 2 {
            if codes[e.id] == 3 { ops.push(Op { code: 7, lo: 0, hi: 0, back: loop_at }); loop_at = -1; }
            if codes[e.id] == 6 { ops.push(Op { code: 8, lo: n.start + 1, hi: n.end_name, .. }); }
            continue;
        }
        if n.parent >= 0 && (codes[n.parent] == 4 || codes[n.parent] == 5) { return 9; }
        let uri = ns::uri(x, nsx, attrs, pool, e.id, q, false); let local = ns::local(q);
        var code = 6;
        if uri == "http://www.w3.org/1999/XSL/Transform" {
            code = if local == "stylesheet" || local == "transform" { 1 } else if local == "template" { 2 } else if local == "for-each" { 3 } else if local == "value-of" { 4 } else if local == "text" { 5 } else { 0 };
        } else if uri != "" { return 9; }
        if code == 0 || (n.depth == 0) != (code == 1) || (n.depth == 1) != (code == 2) || (code == 2 && e.id != 1) { return 9; }
        codes.push(code); var lo = 0; var hi = 0;
        for j in n.first..n.after {
            let a = attrs[j]; let key = x[a.key..a.end_key]; if ns::declaration(key) { continue; }
            if code >= 5 || key != (if code == 1 { "version" } else if code == 2 { "match" } else { "select" }) { off = a.key; return 9; }
            lo = a.value; hi = a.stop;
        }
        let v = pool[lo..hi];
        if (code == 1 && v != "1.0") || (code == 2 && v != "/") { return 9; }
        if code == 3 || code == 4 {
            if !path(v, code == 3, loop_at >= 0) { return 9; }
            if code == 3 { loop_at = ops.len; }
            ops.push(Op { code: code, lo: lo, hi: hi, .. });
        }
        if code == 6 { ops.push(Op { code: 6, lo: n.start + 1, hi: n.end_name, .. }); }
    }
    return 0;
}
fn escaped(text: const u8[:], out: u8[>..]&, max: i64) -> bool {
    for c in text {
        if c == 38 { out.append("&amp;"); } else if c == 60 { out.append("&lt;"); } else if c == 62 { out.append("&gt;"); } else if c == 13 { out.append("&#13;"); } else { out.push(c); }
        if out.len > max { return false; }
    }
    return true;
}
fn child(s: const u8[:], nodes: const markup::Node[:], id: i64, start: i64, tag: const u8[:]) -> i64 {
    var j = start; while j < nodes[id].next { if markup::name(s, nodes[j]) == tag { return j; } j = nodes[j].next; } return -1;
}
fn value(s: const u8[:], nodes: const markup::Node[:], attrs: const markup::Attr[:], events: const markup::Event[:], data: const u8[:], id: i64, q: const u8[:], out: u8[>..]&, max: i64) -> bool {
    var target = id;
    if q[0] == 64 {
        let j = markup::attr(s, nodes[id], attrs, q[1..]); if j < 0 { return true; }
        let a = attrs[j]; return escaped(data[a.value..a.stop], out, max);
    }
    if q[0] == 47 {
        let root, tag, ok = split_once(q[1..], "/"); if root != markup::name(s, nodes[0]) { return true; }
        if ok { target = child(s, nodes, 0, 1, tag); }
    } else if q != "." { target = child(s, nodes, id, id + 1, q); }
    if target < 0 { return true; }
    for e in events { if e.kind == 3 && e.id >= target && e.id < nodes[target].next { if !escaped(data[e.lo..e.hi], out, max) { return false; } } }
    return true;
}
fn transform_tree(src: const u8[:], sheet: const u8[:], depth: i64, budget: i64, out: u8[>..]&, in_sheet: bool&, off: i64&) -> i64 {
    var ops: Op[>..] = []; var pool = str(""); in_sheet = true;
    let rc = compile(sheet, depth, ops, pool, off); if rc != 0 { return rc; }
    var nodes: markup::Node[>..] = []; var attrs: markup::Attr[>..] = []; var events: markup::Event[>..] = []; var data = str(""); in_sheet = false;
    let err = markup::parse(src, depth, nodes, attrs, events, data, off); if err != 0 { return err; }
    for a in attrs { let key = src[a.key..a.end_key]; if ns::declaration(key) || ns::local(key) != key { off = a.key; return 10; } }
    for n in nodes { let q = markup::name(src, n); if ns::local(q) != q { off = n.start; return 10; } }
    var buf = str(""); var pc = 0; var id = 0; if budget < 0 { return 11; }
    while pc < ops.len {
        let op = ops[pc]; pc += 1;
        if op.code == 3 {
            let root, tag, ok = split_once(pool[op.lo + 1..op.hi], "/");
            let first = if id == 0 { 1 } else { nodes[id].next };
            id = if root == markup::name(src, nodes[0]) { child(src, nodes, 0, first, tag) } else { -1 };
            if id < 0 { while pc < ops.len && ops[pc].code != 7 { pc += 1; } pc += 1; id = 0; }
        } else if op.code == 7 { pc = op.back; }
        else if op.code == 4 { if !value(src, nodes, attrs, events, data, id, pool[op.lo..op.hi], buf, budget) { return 11; } }
        else if op.code == 5 { if !escaped(pool[op.lo..op.hi], buf, budget) { return 11; } }
        else { buf.push(60); if op.code == 8 { buf.push(47); } buf.append(sheet[op.lo..op.hi]); buf.push(62); }
        if buf.len > budget { return 11; }
    }
    out.append(buf); return 0;
}
