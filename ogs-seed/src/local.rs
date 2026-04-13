use std::{error::Error, fs, path::Path};

use rusqlite::Connection;
use serde::Deserialize;

use crate::db;
use crate::models::{Collection, PuzzleData, PuzzleDetail};

// one json per collection, ids >= 900_000_000 to never collide with OGS
const LOCAL_DIR: &str = "local";
pub(crate) const RESERVED_ID_START: u32 = 900_000_000;

#[derive(Deserialize)]
struct LocalFile {
    collection: LocalCollection,
    puzzles: Vec<LocalPuzzle>,
}

#[derive(Deserialize)]
struct LocalCollection {
    id: u32,
    name: String,
    rating: f64,
}

#[derive(Deserialize)]
struct LocalPuzzle {
    id: u32,
    name: String,
    rank: Option<i32>,
    description: Option<String>,
    width: u32,
    height: u32,
    initial_player: String,
    initial_state: serde_json::Value,
    move_tree: serde_json::Value,
}

pub fn import(conn: &Connection) -> Result<usize, Box<dyn Error>> {
    import_from(conn, LOCAL_DIR)
}

pub fn import_from(conn: &Connection, dir: &str) -> Result<usize, Box<dyn Error>> {
    if !Path::new(dir).exists() {
        return Ok(0);
    }
    // the json files own these rows, drop the old ones first
    conn.execute(
        "DELETE FROM puzzles WHERE collection_id >= ?1",
        [RESERVED_ID_START],
    )?;
    conn.execute(
        "DELETE FROM collections WHERE id >= ?1",
        [RESERVED_ID_START],
    )?;
    let mut count = 0;
    for entry in fs::read_dir(dir)? {
        let path = entry?.path();
        if path.extension().and_then(|e| e.to_str()) != Some("json") {
            continue;
        }
        let file: LocalFile = serde_json::from_str(&fs::read_to_string(&path)?)
            .map_err(|e| format!("{}: {e}", path.display()))?;
        if file.collection.id < RESERVED_ID_START {
            return Err(format!(
                "{}: collection id {} outside the reserved range (>= {RESERVED_ID_START})",
                path.display(),
                file.collection.id
            )
            .into());
        }
        db::insert_collection(
            conn,
            &[Collection {
                id: file.collection.id,
                name: file.collection.name.clone(),
                puzzle_count: file.puzzles.len() as u32,
                rating: file.collection.rating,
                rating_count: 9999,
            }],
        )?;
        for p in &file.puzzles {
            if p.id < RESERVED_ID_START {
                return Err(format!(
                    "{}: puzzle id {} outside the reserved range",
                    path.display(),
                    p.id
                )
                .into());
            }
            let detail = PuzzleDetail {
                id: p.id,
                name: p.name.clone(),
                rating: file.collection.rating,
                rating_count: 9999,
                rank: p.rank,
                puzzle: PuzzleData {
                    width: p.width,
                    height: p.height,
                    initial_player: p.initial_player.clone(),
                    puzzle_description: p.description.clone(),
                    initial_state: p.initial_state.clone(),
                    move_tree: p.move_tree.clone(),
                    puzzle_type: None,
                    puzzle_player_move_mode: None,
                    puzzle_opponent_move_mode: None,
                },
            };
            db::insert_puzzle(conn, &detail, file.collection.id)?;
            count += 1;
        }
    }
    Ok(count)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn imports_a_local_collection() -> Result<(), Box<dyn Error>> {
        let dir = std::env::temp_dir().join("makago_local_test");
        let _ = fs::remove_dir_all(&dir);
        fs::create_dir_all(&dir)?;
        fs::write(
            dir.join("tuto.json"),
            r#"{
                "collection": {"id": 900000001, "name": "[MakaGO] Test", "rating": 5.0},
                "puzzles": [{
                    "id": 900000101,
                    "name": "capture",
                    "rank": 0,
                    "description": "Take the white stone.",
                    "width": 9,
                    "height": 9,
                    "initial_player": "black",
                    "initial_state": {"black": "basc", "white": "bb"},
                    "move_tree": {"x": -1, "y": -1, "branches": [
                        {"x": 1, "y": 2, "correct_answer": true, "text": "Captured!"}
                    ]}
                }]
            }"#,
        )?;

        let conn = db::open(":memory:")?;
        db::init_schema(&conn)?;
        let n = import_from(&conn, dir.to_str().unwrap())?;
        assert_eq!(n, 1);

        let name: String = conn.query_row(
            "SELECT name FROM collections WHERE id = 900000001",
            [],
            |r| r.get(0),
        )?;
        assert_eq!(name, "[MakaGO] Test");
        let desc: String = conn.query_row(
            "SELECT description FROM puzzles WHERE id = 900000101",
            [],
            |r| r.get(0),
        )?;
        assert!(desc.contains("white stone"));

        // twice must not duplicate
        assert_eq!(import_from(&conn, dir.to_str().unwrap())?, 1);
        let count: i64 = conn.query_row("SELECT COUNT(*) FROM puzzles", [], |r| r.get(0))?;
        assert_eq!(count, 1);
        Ok(())
    }

    #[test]
    fn dropping_a_puzzle_from_a_file_drops_it_from_the_db() -> Result<(), Box<dyn Error>> {
        let dir = std::env::temp_dir().join("makago_local_purge_test");
        let _ = fs::remove_dir_all(&dir);
        fs::create_dir_all(&dir)?;
        let write = |puzzles: &str| -> Result<(), Box<dyn Error>> {
            fs::write(
                dir.join("tuto.json"),
                format!(
                    r#"{{"collection": {{"id": 900000001, "name": "[MakaGO] T", "rating": 5.0}},
                        "puzzles": [{puzzles}]}}"#
                ),
            )?;
            Ok(())
        };
        let one = r#"{"id": 900001001, "name": "a", "rank": 0, "description": null,
            "width": 9, "height": 9, "initial_player": "black",
            "initial_state": {"black": "", "white": "bb"},
            "move_tree": {"x": -1, "y": -1, "branches": [
                {"x": 1, "y": 0, "correct_answer": true}]}}"#;
        let two = r#"{"id": 900001002, "name": "b", "rank": 0, "description": null,
            "width": 9, "height": 9, "initial_player": "black",
            "initial_state": {"black": "", "white": "cc"},
            "move_tree": {"x": -1, "y": -1, "branches": [
                {"x": 2, "y": 1, "correct_answer": true}]}}"#;

        let conn = db::open(":memory:")?;
        db::init_schema(&conn)?;
        write(&format!("{one},{two}"))?;
        assert_eq!(import_from(&conn, dir.to_str().unwrap())?, 2);

        // the second puzzle leaves the file, it must leave the db too
        write(one)?;
        assert_eq!(import_from(&conn, dir.to_str().unwrap())?, 1);
        let left: i64 = conn.query_row(
            "SELECT COUNT(*) FROM puzzles WHERE id = 900001002",
            [],
            |r| r.get(0),
        )?;
        assert_eq!(left, 0);
        let count: i64 = conn.query_row("SELECT COUNT(*) FROM puzzles", [], |r| r.get(0))?;
        assert_eq!(count, 1);
        Ok(())
    }
}
