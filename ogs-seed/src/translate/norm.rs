use sha2::{Digest, Sha256};

// MUST give the same bytes as _cleanText in app/lib/engine/move_tree.dart.
// One space of difference and the app finds no translation, without any error.
pub fn clean(raw: &str) -> String {
    let mut out = String::with_capacity(raw.len());
    let bytes: Vec<char> = raw.chars().collect();
    let mut i = 0;

    while i < bytes.len() {
        if bytes[i] == '<' {
            if let Some(end) = bytes[i..].iter().position(|c| *c == '>') {
                let tag: String = bytes[i + 1..i + end].iter().collect();
                let name = tag.trim().trim_start_matches('/').to_ascii_lowercase();
                if name == "br" || name.starts_with("br ") || name == "br/" {
                    out.push('\n');
                }
                i += end + 1;
                continue;
            }
        }
        out.push(bytes[i]);
        i += 1;
    }

    out.replace("&lt;", "<")
        .replace("&gt;", ">")
        .replace("&nbsp;", " ")
        .replace("&amp;", "&")
        .trim()
        .to_string()
}

pub fn hash(cleaned: &str) -> String {
    let mut out = String::new();
    for b in Sha256::digest(cleaned.as_bytes()) {
        out.push_str(&format!("{b:02x}"));
    }
    out
}

#[cfg(test)]
mod tests {
    use super::*;

    // keep these cases in sync with app/test/move_tree_test.dart
    #[test]
    fn strips_html_like_the_app_does() {
        assert_eq!(clean("<b>WRONG!</b>"), "WRONG!");
        assert_eq!(
            clean("line one<br>line two &amp; more"),
            "line one\nline two & more"
        );
        assert_eq!(clean("<b></b>"), "");
        assert_eq!(clean("  spaced  "), "spaced");
        assert_eq!(clean("a<br/>b"), "a\nb");
        assert_eq!(clean("a<BR />b"), "a\nb");
    }

    // same inputs and same hex as app/test/move_tree_test.dart
    #[test]
    fn hash_contract_shared_with_the_app() {
        assert_eq!(
            hash(&clean("<b>WRONG!</b>")),
            "959e683ca7563084990398c3c9f0507b29ddce4571dcc2c439aad6131151f983"
        );
        assert_eq!(
            hash(&clean("line one<br>line two &amp; more")),
            "bc5c7aa762e06f7747e047c4bcce881929f1c7885dd3b2891f9646a51bb641c8"
        );
        assert_eq!(
            hash(&clean("  spaced  ")),
            "4cf28831d09470e8185fbb6ace85c0ae1238bebb05972737d6422c7ff8783cce"
        );
        assert_eq!(
            hash(&clean("a<br/>b")),
            "7e18f737311b2dc3b2f269dd78396b0351f14fb66efa879f768cb23181883c78"
        );
    }

    #[test]
    fn hash_is_lowercase_hex_sha256() {
        let h = hash("WRONG!");
        assert_eq!(h.len(), 64);
        assert!(
            h.chars()
                .all(|c| c.is_ascii_hexdigit() && !c.is_ascii_uppercase())
        );
        assert_eq!(h, hash("WRONG!"));
        assert_ne!(h, hash("wrong!"));
    }
}
