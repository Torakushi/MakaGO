use std::collections::HashSet;

use rusqlite::Connection;
use serde::Deserialize;

use super::models::MoveNode;
use super::norm;

pub fn init_schema(conn: &Connection) -> rusqlite::Result<()> {
    conn.execute(
        "CREATE TABLE IF NOT EXISTS translations (
            lang        TEXT NOT NULL,
            hash        TEXT NOT NULL,
            translation TEXT NOT NULL,
            PRIMARY KEY (lang, hash)
        )",
        [],
    )?;

    Ok(())
}

pub fn strip_tutorial_prefix(name: &str) -> &str {
    match name.strip_prefix("[MakaGO]") {
        Some(rest) => rest.trim_start(),
        None => name,
    }
}

// trees can be huge, one row at a time
pub fn collect_source_texts(
    conn: &Connection,
) -> Result<HashSet<String>, Box<dyn std::error::Error>> {
    let mut res: HashSet<String> = HashSet::new();

    let mut stmt = conn.prepare(
        "SELECT DISTINCT name FROM collections
         WHERE EXISTS (SELECT 1 FROM puzzles p WHERE p.collection_id = collections.id)",
    )?;
    let mut rows = stmt.query([])?;
    while let Some(row) = rows.next()? {
        let name: String = row.get(0)?;
        let cleaned = norm::clean(strip_tutorial_prefix(&name));
        if !cleaned.is_empty() {
            res.insert(cleaned);
        }
    }

    // tutorial names only. OGS names are "Problem 24" or an author, not worth
    // the hours
    let mut stmt = conn.prepare(
        "SELECT name FROM puzzles WHERE collection_id >= ?1 AND name IS NOT NULL",
    )?;
    let mut rows = stmt.query([crate::local::RESERVED_ID_START])?;
    while let Some(row) = rows.next()? {
        let name: String = row.get(0)?;
        let cleaned = norm::clean(&name);
        if !cleaned.is_empty() {
            res.insert(cleaned);
        }
    }

    let mut stmt = conn.prepare("SELECT id, description, move_tree FROM puzzles")?;
    let mut rows = stmt.query([])?;
    while let Some(row) = rows.next()? {
        let maybe_desc: Option<String> = row.get(1)?;
        if let Some(description) = maybe_desc {
            let cleaned = norm::clean(&description);
            if !cleaned.is_empty() {
                res.insert(cleaned);
            }
        }

        // a bad tree only skips its puzzle
        let mut failure: Option<String> = None;
        match tree_json(row.get_ref(2)?) {
            Ok(json) => match parse_move_tree(&json) {
                Ok(node) => add_move_tree_texts(&mut res, &node),
                Err(e) => failure = Some(e.to_string()),
            },
            Err(e) => failure = Some(e.to_string()),
        }
        if let Some(e) = failure {
            let id: i64 = row.get(0)?;
            eprintln!("puzzle {id}: move_tree unreadable, skipped ({e})");
        }
    }

    Ok(res)
}

pub fn existing_hashes(conn: &Connection, lang: &str) -> rusqlite::Result<HashSet<String>> {
    let mut stmt = conn.prepare("SELECT hash FROM translations WHERE lang = ?1")?;
    let rows = stmt.query_map([lang], |row| row.get::<_, String>(0))?;
    rows.collect()
}

pub fn insert(
    conn: &mut Connection,
    lang: &str,
    pairs: &[(String, String)],
) -> rusqlite::Result<()> {
    let tx = conn.transaction()?;
    {
        let mut stmt = tx.prepare(
            "INSERT OR REPLACE INTO translations (lang, hash, translation) VALUES (?1, ?2, ?3)",
        )?;
        for (hash, translation) in pairs {
            stmt.execute((lang, hash, translation))?;
        }
    }
    tx.commit()
}

// the tree is json text, or a zlib blob after pack.rs
fn tree_json(value: rusqlite::types::ValueRef) -> Result<String, Box<dyn std::error::Error>> {
    use rusqlite::types::ValueRef;
    match value {
        ValueRef::Text(t) => Ok(String::from_utf8(t.to_vec())?),
        ValueRef::Blob(b) => {
            let mut out = String::new();
            std::io::Read::read_to_string(&mut flate2::read::ZlibDecoder::new(b), &mut out)?;
            Ok(out)
        }
        other => Err(format!("move_tree is {}", other.data_type()).into()),
    }
}

// serde_json stops at 128, trees go to 324. serde_stacker grows the stack
fn parse_move_tree(json: &str) -> Result<MoveNode, serde_json::Error> {
    let mut de = serde_json::Deserializer::from_str(json);
    de.disable_recursion_limit();
    MoveNode::deserialize(serde_stacker::Deserializer::new(&mut de))
}

fn add_move_tree_texts(set: &mut HashSet<String>, root: &MoveNode) {
    let mut stack = vec![root];
    while let Some(node) = stack.pop() {
        if let Some(text) = &node.text {
            let cleaned = norm::clean(text);
            if !cleaned.is_empty() {
                set.insert(cleaned);
            }
        }
        stack.extend(node.branches.iter());
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn tree(json: &str) -> MoveNode {
        parse_move_tree(json).unwrap()
    }

    fn puzzles_db() -> rusqlite::Result<Connection> {
        let conn = Connection::open_in_memory()?;
        conn.execute(
            "CREATE TABLE puzzles (id INTEGER PRIMARY KEY, collection_id INTEGER, name TEXT, description TEXT, move_tree TEXT)",
            [],
        )?;
        conn.execute(
            "CREATE TABLE collections (id INTEGER PRIMARY KEY, name TEXT)",
            [],
        )?;
        Ok(conn)
    }

    fn add_puzzle(
        conn: &Connection,
        id: u32,
        description: Option<&str>,
        move_tree: &str,
    ) -> rusqlite::Result<()> {
        conn.execute(
            "INSERT INTO puzzles (id, collection_id, description, move_tree) VALUES (?1, 1, ?2, ?3)",
            (id, description, move_tree),
        )?;
        Ok(())
    }

    // no fixed ceiling, so 2000 levels must parse too
    #[test]
    fn a_very_deep_tree_still_parses() {
        let depth = 2000;
        let mut json = String::new();
        for i in 0..depth {
            json.push_str(&format!(r#"{{"text":"move {i}","branches":["#));
        }
        json.push_str(r#"{"text":"leaf"}"#);
        for _ in 0..depth {
            json.push_str("]}");
        }

        let node = tree(&json);
        let mut levels = 1;
        let mut current = &node;
        while let Some(next) = current.branches.first() {
            levels += 1;
            current = next;
        }
        assert_eq!(levels, depth + 1);
        assert_eq!(current.text.as_deref(), Some("leaf"));
    }

    #[test]
    fn add_all_text_from_move_node() {
        let mut res = HashSet::new();
        add_move_tree_texts(
            &mut res,
            &tree(
                r#"{
                    "x": -1, "y": -1, "text": "hello",
                    "branches": [
                        {"x": 1, "y": 1, "text": "there",
                         "branches": [{"x": 2, "y": 3}]},
                        {"x": 1, "y": 1, "text": "general",
                         "branches": [{"x": 2, "y": 3, "text": "Kenobi"}]}
                    ]
                }"#,
            ),
        );

        assert_eq!(res.len(), 4);
        for text in ["hello", "there", "general", "Kenobi"] {
            assert!(res.contains(text), "missing {text}");
        }
    }

    #[test]
    fn texts_are_cleaned_and_deduped() {
        let mut res = HashSet::new();
        add_move_tree_texts(
            &mut res,
            &tree(
                r#"{
                    "x": -1, "y": -1,
                    "branches": [
                        {"x": 0, "y": 0, "text": "<b>WRONG!</b>"},
                        {"x": 1, "y": 0, "text": " WRONG! "},
                        {"x": 2, "y": 0, "text": "<b></b>"}
                    ]
                }"#,
            ),
        );

        assert_eq!(res, HashSet::from(["WRONG!".to_string()]));
    }

    #[test]
    fn deep_tree_does_not_blow_the_stack() {
        let depth = 5_000;
        let mut json = String::new();
        for _ in 0..depth {
            json.push_str(r#"{"x":0,"y":0,"branches":["#);
        }
        json.push_str(r#"{"x":0,"y":0,"text":"deep"}"#);
        for _ in 0..depth {
            json.push_str("]}");
        }

        let mut res = HashSet::new();
        add_move_tree_texts(&mut res, &tree(&json));
        assert!(res.contains("deep"));
    }

    #[test]
    fn collect_takes_descriptions_and_tree_texts() -> Result<(), Box<dyn std::error::Error>> {
        let conn = puzzles_db()?;
        add_puzzle(
            &conn,
            1,
            Some("<b>Black to live</b>"),
            r#"{"x":-1,"y":-1,"branches":[{"x":0,"y":0,"text":"WRONG!"}]}"#,
        )?;
        add_puzzle(
            &conn,
            2,
            None,
            r#"{"x":-1,"y":-1,"branches":[{"x":1,"y":1,"text":" WRONG! "}]}"#,
        )?;

        let texts = collect_source_texts(&conn)?;

        assert_eq!(
            texts,
            HashSet::from(["Black to live".to_string(), "WRONG!".to_string()])
        );
        Ok(())
    }

    #[test]
    fn collect_takes_the_names_of_collections_with_puzzles()
    -> Result<(), Box<dyn std::error::Error>> {
        let conn = puzzles_db()?;
        conn.execute_batch(
            "INSERT INTO collections VALUES
                (1, '<b>Shape problems</b>'),
                (2, 'Empty shelf'),
                (3, '<Joseki for beginners>'),
                (900000001, '[MakaGO] Capturing Stones');
             INSERT INTO puzzles (id, collection_id, name, description, move_tree) VALUES
                (10, 1, 'Problem 24', NULL, '{\"x\":-1,\"y\":-1}'),
                (11, 3, NULL, NULL, '{\"x\":-1,\"y\":-1}'),
                (12, 900000001, 'Capture in atari', NULL, '{\"x\":-1,\"y\":-1}');",
        )?;

        let texts = collect_source_texts(&conn)?;

        // clean() eats '<Joseki for beginners>' as one tag
        assert_eq!(
            texts,
            HashSet::from([
                "Shape problems".to_string(),
                "Capturing Stones".to_string(),
                "Capture in atari".to_string(),
            ])
        );
        Ok(())
    }

    #[test]
    fn collect_reads_zlib_trees_from_a_restored_master()
    -> Result<(), Box<dyn std::error::Error>> {
        use std::io::Write;
        let conn = puzzles_db()?;
        let mut enc = flate2::write::ZlibEncoder::new(
            Vec::new(),
            flate2::Compression::best(),
        );
        enc.write_all(br#"{"x":-1,"y":-1,"branches":[{"x":0,"y":0,"text":"deep in a blob"}]}"#)?;
        conn.execute(
            "INSERT INTO puzzles (id, collection_id, description, move_tree) VALUES (1, 1, NULL, ?1)",
            [enc.finish()?],
        )?;

        let texts = collect_source_texts(&conn)?;
        assert_eq!(texts, HashSet::from(["deep in a blob".to_string()]));
        Ok(())
    }

    #[test]
    fn a_broken_move_tree_skips_one_puzzle_only() -> Result<(), Box<dyn std::error::Error>> {
        let conn = puzzles_db()?;
        add_puzzle(&conn, 1, None, "not json at all")?;
        add_puzzle(&conn, 2, Some("ok"), r#"{"x":0,"y":0,"text":"fine"}"#)?;

        let texts = collect_source_texts(&conn)?;

        assert_eq!(texts, HashSet::from(["ok".to_string(), "fine".to_string()]));
        Ok(())
    }

    #[test]
    fn insert_then_read_back_hashes() -> Result<(), Box<dyn std::error::Error>> {
        let mut conn = Connection::open_in_memory()?;
        init_schema(&conn)?;

        insert(
            &mut conn,
            "fr",
            &[
                ("h1".to_string(), "faux !".to_string()),
                ("h2".to_string(), "correct !".to_string()),
            ],
        )?;
        insert(&mut conn, "ja", &[("h1".to_string(), "違う！".to_string())])?;

        assert_eq!(
            existing_hashes(&conn, "fr")?,
            HashSet::from(["h1".to_string(), "h2".to_string()])
        );
        assert_eq!(
            existing_hashes(&conn, "ja")?,
            HashSet::from(["h1".to_string()])
        );
        assert!(existing_hashes(&conn, "de")?.is_empty());

        let fr: String = conn.query_row(
            "SELECT translation FROM translations WHERE lang = 'fr' AND hash = 'h1'",
            [],
            |r| r.get(0),
        )?;
        assert_eq!(fr, "faux !");

        Ok(())
    }

    #[test]
    fn insert_replaces_an_existing_translation() -> Result<(), Box<dyn std::error::Error>> {
        let mut conn = Connection::open_in_memory()?;
        init_schema(&conn)?;

        insert(
            &mut conn,
            "fr",
            &[("h1".to_string(), "premier".to_string())],
        )?;
        insert(&mut conn, "fr", &[("h1".to_string(), "second".to_string())])?;

        let count: i64 = conn.query_row("SELECT COUNT(*) FROM translations", [], |r| r.get(0))?;
        assert_eq!(count, 1);

        let text: String = conn.query_row(
            "SELECT translation FROM translations WHERE hash = 'h1'",
            [],
            |r| r.get(0),
        )?;
        assert_eq!(text, "second");

        Ok(())
    }
}
