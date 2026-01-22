use std::collections::HashSet;

use crate::models::{Collection, PuzzleDetail};
use rusqlite::{Connection, params};

pub fn open(path: &str) -> rusqlite::Result<Connection> {
    Connection::open(path)
}

pub fn init_schema(conn: &Connection) -> rusqlite::Result<()> {
    conn.execute(
        "CREATE TABLE IF NOT EXISTS collections (
            id            INTEGER  PRIMARY KEY,
            name          TEXT    NOT NULL,
            puzzle_count  INTEGER  NOT NULL,
            rating        REAL   NOT NULL,
            rating_count  INTEGER  NOT NULL
        )",
        [],
    )?;

    conn.execute(
        "CREATE TABLE IF NOT EXISTS puzzles (
            id             INTEGER PRIMARY KEY,
            collection_id  INTEGER NOT NULL,
            name           TEXT    NOT NULL,
            width          INTEGER NOT NULL,
            height         INTEGER NOT NULL,
            initial_player TEXT    NOT NULL,
            description    TEXT,
            initial_state  TEXT    NOT NULL,
            move_tree      TEXT    NOT NULL,
            rating         REAL    NOT NULL,
            rating_count   INTEGER NOT NULL,
            rank           INTEGER,
            root_marks     INTEGER NOT NULL DEFAULT 0
        )",
        [],
    )?;

    Ok(())
}

// root node only. A puzzle starting with marks is usually a lesson
pub fn root_marks(move_tree: &serde_json::Value) -> u32 {
    move_tree
        .get("marks")
        .and_then(|m| m.as_array())
        .map_or(0, |a| a.len() as u32)
}

pub fn insert_collection(conn: &Connection, cs: &[Collection]) -> rusqlite::Result<()> {
    for c in cs {
        conn.execute(
            "INSERT OR REPLACE INTO collections
                (id, name, puzzle_count, rating, rating_count)
                VALUES (?1, ?2, ?3, ?4, ?5)
            ",
            params![c.id, c.name, c.puzzle_count, c.rating, c.rating_count],
        )?;
    }
    Ok(())
}

// good collections only. Tutorials are local, OGS ignores them
pub fn good_collection_ids(
    conn: &Connection,
    min_rating: f64,
    min_votes: u32,
) -> rusqlite::Result<Vec<u32>> {
    conn.prepare(
        "SELECT id FROM collections
         WHERE rating >= ?1 AND rating_count >= ?2 AND id < ?3",
    )?
    .query_map(
        params![min_rating, min_votes, crate::local::RESERVED_ID_START],
        |row| row.get(0),
    )?
    .collect::<rusqlite::Result<Vec<u32>>>()
}

// initial_state and move_tree are stored as raw json text
pub fn insert_puzzle(
    conn: &Connection,
    puzzle_detail: &PuzzleDetail,
    collection_id: u32,
) -> rusqlite::Result<()> {
    conn.execute(
        "INSERT OR REPLACE INTO puzzles
            (id, collection_id, name, width, height, initial_player, description, initial_state, move_tree, rating, rating_count, rank, root_marks)
            VALUES (?1, ?2, ?3, ?4, ?5, ?6, ?7, ?8, ?9, ?10, ?11, ?12, ?13)
        ",
        params![
            puzzle_detail.id,
            collection_id,
            puzzle_detail.name,
            puzzle_detail.puzzle.width,
            puzzle_detail.puzzle.height,
            puzzle_detail.puzzle.initial_player,
            puzzle_detail.puzzle.puzzle_description,
            puzzle_detail.puzzle.initial_state.to_string(),
            puzzle_detail.puzzle.move_tree.to_string(),
            puzzle_detail.rating,
            puzzle_detail.rating_count,
            puzzle_detail.rank,
            root_marks(&puzzle_detail.puzzle.move_tree)
        ],
    )?;
    Ok(())
}

// already stored, a re-run skips them
pub fn existing_puzzle_ids(conn: &Connection) -> rusqlite::Result<HashSet<u32>> {
    conn.prepare("SELECT id from puzzles")?
        .query_map([], |row| row.get(0))?
        .collect::<rusqlite::Result<HashSet<u32>>>()
}

#[cfg(test)]
mod tests {

    use super::*;

    fn sample(id: u32, name: &str) -> Collection {
        Collection {
            id,
            name: name.into(),
            puzzle_count: 0,
            rating: 0.0,
            rating_count: 0,
        }
    }

    #[test]
    fn insert_then_count() -> rusqlite::Result<()> {
        let conn = Connection::open_in_memory()?;
        init_schema(&conn)?;
        let collections = vec![sample(1, "a"), sample(2, "b")];
        insert_collection(&conn, &collections)?;

        let count: i64 =
            conn.query_row("SELECT COUNT(*) FROM collections", [], |row| row.get(0))?;
        assert_eq!(count, 2);

        Ok(())
    }

    #[test]
    fn good_ids_leave_the_tutorials_out() -> rusqlite::Result<()> {
        let conn = Connection::open_in_memory()?;
        init_schema(&conn)?;
        conn.execute_batch(
            "INSERT INTO collections VALUES
                (1, 'good', 10, 4.5, 30),
                (2, 'weak', 10, 2.0, 30),
                (900000001, '[MakaGO] Test', 1, 5.0, 9999)",
        )?;

        assert_eq!(good_collection_ids(&conn, 3.0, 20)?, vec![1]);
        Ok(())
    }

    #[test]
    fn insert_puzzle_then_read_move_tree() -> rusqlite::Result<()> {
        let conn = Connection::open_in_memory()?;
        init_schema(&conn)?;

        let pd: PuzzleDetail = serde_json::from_str(
            r#"{
                "id": 19357,
                "name": "p",
                "rating": 4.0,
                "rating_count": 5,
                "rank": 15,
                "collection": 2571,
                "puzzle": {
                    "width": 19,
                    "height": 19,
                    "initial_player": "black",
                    "initial_state": { "black": "aa", "white": "bb" },
                    "move_tree": {
                        "x": -1,
                        "y": -1,
                        "branches": [ { "x": 0, "y": 0, "correct_answer": true } ]
                    }
                }
            }"#,
        )
        .unwrap();

        insert_puzzle(&conn, &pd, 2571)?;

        let count: i64 = conn.query_row("SELECT COUNT(*) FROM puzzles", [], |r| r.get(0))?;
        assert_eq!(count, 1);

        let move_tree: String =
            conn.query_row("SELECT move_tree FROM puzzles WHERE id = 19357", [], |r| {
                r.get(0)
            })?;
        assert!(move_tree.contains("correct_answer"));

        let rank: Option<i32> =
            conn.query_row("SELECT rank FROM puzzles WHERE id = 19357", [], |r| {
                r.get(0)
            })?;
        assert_eq!(rank, Some(15));

        let marks: u32 =
            conn.query_row("SELECT root_marks FROM puzzles WHERE id = 19357", [], |r| {
                r.get(0)
            })?;
        assert_eq!(marks, 0);

        Ok(())
    }

    #[test]
    fn root_marks_counts_the_list_on_the_root_only() {
        let tree: serde_json::Value = serde_json::from_str(
            r#"{
                "x": -1, "y": -1,
                "marks": [
                    {"x": 3, "y": 3, "marks": {"letter": "A"}},
                    {"x": 5, "y": 3, "marks": {"triangle": true}}
                ],
                "branches": [
                    {"x": 3, "y": 3, "correct_answer": true,
                     "marks": [{"x": 0, "y": 0, "marks": {"circle": true}}]}
                ]
            }"#,
        )
        .unwrap();
        assert_eq!(root_marks(&tree), 2);

        // marks is a list, a map counts as zero
        assert_eq!(root_marks(&serde_json::json!({"x": -1, "y": -1})), 0);
        assert_eq!(
            root_marks(&serde_json::json!({"marks": {"letter": "A"}})),
            0
        );
    }

}
