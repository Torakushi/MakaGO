use std::fs;
use std::io;
use std::io::Write;
use std::str::FromStr;

use flate2::Compression;
use flate2::write::{GzEncoder, ZlibEncoder};
use rusqlite::Connection;

use super::models::Lang;
use super::norm;
use super::store;

// languages shipped inside the apk, the others go to release packs
const EMBEDDED: [&str; 2] = ["en", "fr"];

const VENDOR_GZ: &str = "../app/assets/puzzles.db.gz";

// one language, gzipped, for the release. The app ATTACHes it
pub fn export(master: &str, lang: &str) -> Result<(), Box<dyn std::error::Error>> {
    let lang = Lang::from_str(lang)?;
    let gz = format!("makago-lang-{}.db.gz", lang.code());
    let rows = export_to(master, lang, &gz)?;
    eprintln!(
        "{rows} {} rows -> {gz} ({} KB)",
        lang.code(),
        fs::metadata(&gz)?.len() / 1024
    );
    Ok(())
}

// apk db: the master minus the pack languages, gzipped in the assets
pub fn vendor(master: &str) -> Result<(), Box<dyn std::error::Error>> {
    let dropped = vendor_to(master, VENDOR_GZ, &EMBEDDED)?;
    eprintln!(
        "kept {}, dropped {dropped} pack rows -> {VENDOR_GZ} ({} KB)",
        EMBEDDED.join("+"),
        fs::metadata(VENDOR_GZ)?.len() / 1024
    );
    Ok(())
}

fn export_to(master: &str, lang: Lang, gz: &str) -> Result<i64, Box<dyn std::error::Error>> {
    let conn = Connection::open(master)?;
    store::init_schema(&conn)?;
    let rows: i64 = conn.query_row(
        "SELECT COUNT(*) FROM translations WHERE lang = ?1",
        [lang.code()],
        |r| r.get(0),
    )?;
    if rows == 0 {
        return Err(format!(
            "no {} rows in {master}, run translate {} first",
            lang.code(),
            lang.code()
        )
        .into());
    }
    drop(conn);

    let raw = format!("{gz}.tmp");
    let _ = fs::remove_file(&raw);
    let pack = Connection::open(&raw)?;
    store::init_schema(&pack)?;
    pack.execute("ATTACH DATABASE ?1 AS master", [master])?;
    pack.execute(
        "INSERT INTO translations
         SELECT lang, hash, translation FROM master.translations WHERE lang = ?1",
        [lang.code()],
    )?;
    pack.execute("DETACH DATABASE master", [])?;
    drop(pack);

    gzip(&raw, gz)?;
    fs::remove_file(&raw)?;
    Ok(rows)
}

fn vendor_to(master: &str, gz: &str, keep: &[&str]) -> Result<usize, Box<dyn std::error::Error>> {
    let raw = format!("{gz}.tmp");
    let _ = fs::remove_file(&raw);
    fs::copy(master, &raw)?;

    let conn = Connection::open(&raw)?;
    store::init_schema(&conn)?;
    let mut langs: Vec<String> = Vec::new();
    {
        let mut stmt = conn.prepare("SELECT DISTINCT lang FROM translations")?;
        let mut rows = stmt.query([])?;
        while let Some(row) = rows.next()? {
            langs.push(row.get(0)?);
        }
    }

    let mut dropped = 0;
    for lang in langs {
        if !keep.contains(&lang.as_str()) {
            dropped += conn.execute("DELETE FROM translations WHERE lang = ?1", [&lang])?;
        }
    }
    let stale = drop_orphan_translations(&conn)?;
    if stale > 0 {
        eprintln!("dropped {stale} translations with no source left");
    }
    compress_move_trees(&conn)?;
    // reclaim the deleted pages
    conn.execute("VACUUM", [])?;
    drop(conn);

    gzip(&raw, gz)?;
    fs::remove_file(&raw)?;
    Ok(dropped)
}

// these translations lost their source
fn drop_orphan_translations(conn: &Connection) -> Result<usize, Box<dyn std::error::Error>> {
    conn.execute_batch("CREATE TEMP TABLE live (hash TEXT PRIMARY KEY)")?;
    {
        let mut stmt = conn.prepare("INSERT OR IGNORE INTO live VALUES (?1)")?;
        for text in store::collect_source_texts(conn)? {
            stmt.execute([norm::hash(&text)])?;
        }
    }
    let gone = conn.execute(
        "DELETE FROM translations WHERE hash NOT IN (SELECT hash FROM live)",
        [],
    )?;
    conn.execute_batch("DROP TABLE live")?;
    Ok(gone)
}

// zip every plain move_tree in place, a blob stays as it is
fn compress_move_trees(conn: &Connection) -> Result<(), Box<dyn std::error::Error>> {
    let ids: Vec<i64> = conn
        .prepare("SELECT id FROM puzzles WHERE typeof(move_tree) = 'text'")?
        .query_map([], |r| r.get(0))?
        .collect::<rusqlite::Result<_>>()?;
    for id in ids {
        let tree: String =
            conn.query_row("SELECT move_tree FROM puzzles WHERE id = ?1", [id], |r| {
                r.get(0)
            })?;
        let mut enc = ZlibEncoder::new(Vec::new(), Compression::best());
        enc.write_all(tree.as_bytes())?;
        conn.execute(
            "UPDATE puzzles SET move_tree = ?1 WHERE id = ?2",
            rusqlite::params![enc.finish()?, id],
        )?;
    }
    Ok(())
}

fn gzip(src: &str, dst: &str) -> io::Result<()> {
    let mut src = fs::File::open(src)?;
    let mut enc = GzEncoder::new(fs::File::create(dst)?, Compression::best());
    io::copy(&mut src, &mut enc)?;
    enc.finish()?;
    Ok(())
}

#[cfg(test)]
mod tests {
    use super::*;

    fn tmp(name: &str) -> String {
        std::env::temp_dir()
            .join(format!("ogs-pack-{}-{name}", std::process::id()))
            .to_str()
            .unwrap()
            .to_string()
    }

    const NOTE: &str = "Capture the stone";
    const TREE: &str = r#"{"x":-1,"y":-1,"branches":
        [{"x":0,"y":0,"correct_answer":true,"text":"Capture the stone"}]}"#;

    fn master_with(path: &str, rows: &[(&str, &str, &str)]) {
        let _ = fs::remove_file(path);
        let conn = Connection::open(path).unwrap();
        store::init_schema(&conn).unwrap();
        crate::db::init_schema(&conn).unwrap();
        conn.execute(
            "INSERT INTO puzzles (id, collection_id, name, width, height,
                initial_player, initial_state, move_tree, rating, rating_count)
             VALUES (1, 1, 'p', 9, 9, 'black', '{}', ?1, 4.0, 5)",
            [TREE],
        )
        .unwrap();
        for (lang, hash, translation) in rows {
            conn.execute(
                "INSERT INTO translations (lang, hash, translation) VALUES (?1, ?2, ?3)",
                (lang, hash, translation),
            )
            .unwrap();
        }
    }

    fn gunzip(gz: &str, dst: &str) {
        let mut dec = flate2::read::GzDecoder::new(fs::File::open(gz).unwrap());
        let mut out = fs::File::create(dst).unwrap();
        io::copy(&mut dec, &mut out).unwrap();
    }

    fn count(db: &str, lang: &str) -> i64 {
        let conn = Connection::open(db).unwrap();
        conn.query_row(
            "SELECT COUNT(*) FROM translations WHERE lang = ?1",
            [lang],
            |r| r.get(0),
        )
        .unwrap()
    }

    #[test]
    fn a_pack_holds_one_language_only() {
        let master = tmp("export-master.db");
        let gz = tmp("export-ja.db.gz");
        let unpacked = tmp("export-ja.db");
        master_with(
            &master,
            &[
                ("en", "h1", "Capture the stone"),
                ("fr", "h1", "Capturez la pierre"),
                ("ja", "h1", "石を取ります"),
                ("ja", "h2", "コウ"),
            ],
        );

        let rows = export_to(&master, Lang::Ja, &gz).unwrap();
        gunzip(&gz, &unpacked);

        assert_eq!(rows, 2);
        assert_eq!(count(&unpacked, "ja"), 2);
        assert_eq!(count(&unpacked, "en"), 0);
        assert_eq!(count(&unpacked, "fr"), 0);
    }

    #[test]
    fn an_empty_language_is_refused() {
        let master = tmp("empty-master.db");
        let gz = tmp("empty-ja.db.gz");
        master_with(&master, &[("fr", "h1", "Capturez la pierre")]);

        let err = export_to(&master, Lang::Ja, &gz).unwrap_err().to_string();
        assert!(err.contains("no ja rows"), "{err}");
    }

    #[test]
    fn vendor_keeps_the_embedded_languages_only() {
        let master = tmp("vendor-master.db");
        let gz = tmp("vendor.db.gz");
        let unpacked = tmp("vendor.db");
        let live = norm::hash(NOTE);
        master_with(
            &master,
            &[
                ("en", &live, "Capture the stone"),
                ("fr", &live, "Capturez la pierre"),
                ("ja", &live, "石を取ります"),
                ("ja", "h2", "コウ"),
            ],
        );

        let dropped = vendor_to(&master, &gz, &["en", "fr"]).unwrap();
        gunzip(&gz, &unpacked);

        assert_eq!(dropped, 2);
        assert_eq!(count(&unpacked, "en"), 1);
        assert_eq!(count(&unpacked, "fr"), 1);
        assert_eq!(count(&unpacked, "ja"), 0);
    }

    #[test]
    fn vendor_drops_translations_whose_source_is_gone() {
        let master = tmp("orphan-master.db");
        let gz = tmp("orphan.db.gz");
        let unpacked = tmp("orphan.db");
        let live = norm::hash(NOTE);
        master_with(
            &master,
            &[
                ("fr", &live, "Capturez la pierre"),
                (
                    "fr",
                    &norm::hash("a note nobody shows anymore"),
                    "vieille note",
                ),
            ],
        );

        vendor_to(&master, &gz, &["en", "fr"]).unwrap();
        gunzip(&gz, &unpacked);

        assert_eq!(count(&unpacked, "fr"), 1);
    }

    #[test]
    fn vendor_stores_the_trees_as_zlib_blobs() {
        let master = tmp("zlib-master.db");
        let gz = tmp("zlib.db.gz");
        let unpacked = tmp("zlib.db");
        master_with(&master, &[("fr", "h1", "Capturez la pierre")]);

        vendor_to(&master, &gz, &["fr"]).unwrap();
        gunzip(&gz, &unpacked);

        let conn = Connection::open(&unpacked).unwrap();
        let blob: Vec<u8> = conn
            .query_row("SELECT move_tree FROM puzzles WHERE id = 1", [], |r| {
                r.get(0)
            })
            .unwrap();
        let mut back = String::new();
        io::Read::read_to_string(&mut flate2::read::ZlibDecoder::new(&blob[..]), &mut back)
            .unwrap();
        assert_eq!(back, TREE);

        // the master itself stays plain text
        let conn = Connection::open(&master).unwrap();
        let plain: String = conn
            .query_row("SELECT move_tree FROM puzzles WHERE id = 1", [], |r| {
                r.get(0)
            })
            .unwrap();
        assert_eq!(plain, TREE);
    }

    #[test]
    fn vendor_from_a_restored_master_leaves_the_blobs_alone() {
        let master = tmp("re-master.db");
        let gz = tmp("re.db.gz");
        let restored = tmp("re-restored.db");
        let gz2 = tmp("re2.db.gz");
        let unpacked = tmp("re2.db");
        master_with(&master, &[("fr", "h1", "Capturez la pierre")]);

        // first vendor, then the gz can be restored back as the master
        vendor_to(&master, &gz, &["fr"]).unwrap();
        gunzip(&gz, &restored);
        vendor_to(&restored, &gz2, &["fr"]).unwrap();
        gunzip(&gz2, &unpacked);

        let conn = Connection::open(&unpacked).unwrap();
        let blob: Vec<u8> = conn
            .query_row("SELECT move_tree FROM puzzles WHERE id = 1", [], |r| {
                r.get(0)
            })
            .unwrap();
        let mut back = String::new();
        io::Read::read_to_string(&mut flate2::read::ZlibDecoder::new(&blob[..]), &mut back)
            .unwrap();
        assert_eq!(back, TREE);
    }
}
