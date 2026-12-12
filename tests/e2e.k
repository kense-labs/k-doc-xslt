import std;
import doc_xslt from "..";
fn main() {
    let src = "<feed><item id='1'><title>茶&amp;水</title></item><skip/><item id='2'><title>&lt;</title></item></feed>";
    let x = "<t:stylesheet version='1.0' xmlns:t='http://www.w3.org/1999/XSL/Transform'><t:template match='/'><list><t:for-each select='/feed/item'><li><t:value-of select='@id'/><t:text>: </t:text><t:value-of select='title'/></li></t:for-each></list></t:template></t:stylesheet>";
    var out = str(""); var side = false; var off = 0;
    assert(doc_xslt::transform_tree(src, x, 8, 128, out, side, off) == 0 && out[..] == "<list><li>1: 茶&amp;水</li><li>2: &lt;</li></list>");
    let size = out.len;
    assert(doc_xslt::xslt_diagnostic(doc_xslt::transform_tree(src, x, 8, size - 1, out, side, off)) == "output limit");
    assert(doc_xslt::transform_tree("<r></x>", x, 8, 128, out, side, off) == 2 && !side && off == 3);
    assert(doc_xslt::transform_tree("", x, 8, 128, out, side, off) == 1);
    assert(doc_xslt::transform_tree(src, "<x a='1' a='2'/>", 8, 128, out, side, off) == 3 && side && off == 9 && out.len == size);
    var repeat = str(""); assert(doc_xslt::transform_tree(src, x, 8, size, repeat, side, off) == 0 && repeat[..] == out[..]); print("E2E OK");
}
