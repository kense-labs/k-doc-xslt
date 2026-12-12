import std;
import doc_xslt from "..";
fn law(index: i64, expected: bool, actual: bool, post: bool) {
    print(index, " ", if expected { 1 } else { 0 }, " ", if actual { 1 } else { 0 }, " ", if post { 1 } else { 0 });
}
fn main() {
    var k = 0;
    let x = "<x:stylesheet xmlns:x='http://www.w3.org/1999/XSL/Transform' version='1.0'><x:template match='/'><r><x:for-each select='/a/b'><x:value-of select='.'/></x:for-each></r></x:template></x:stylesheet>";
    for count in 6 { for hit in [true, false] { for text in ["z", "&amp;", "&lt;", "中"] { for extra in -1..2 {
        var src = str("<a>"); var want = str("!<r>");
        for i in count { src.append(if hit { "<b>" } else { "<c>" }); src.append(text); src.append(if hit { "</b>" } else { "</c>" }); if hit { want.append(text); } }
        src.append("</a>"); want.append("</r>");
        var out = str("!"); var side = false; var off = 0; let rc = doc_xslt::transform_tree(src, x, 6, want.len - 1 + extra, out, side, off);
        let ok = !side && (if extra >= 0 { out[..] == want[..] } else { rc == 11 && out[..] == "!" });
        law(k, extra >= 0, rc == 0, ok); k += 1;
    } } } }
}
