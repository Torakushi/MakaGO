// repairs on the stored rows, no model. One rule file per language
mod en;
mod fr;

use std::collections::HashMap;

use rusqlite::Connection;

use super::models::Lang;
use super::{norm, store};

pub fn run(conn: &mut Connection, lang: Lang) -> Result<(), Box<dyn std::error::Error>> {
    let mut sources: HashMap<String, String> = HashMap::new();
    for text in store::collect_source_texts(conn)? {
        sources.insert(norm::hash(&text), text);
    }

    let mut rows: Vec<(String, String)> = Vec::new();
    {
        let mut stmt =
            conn.prepare("SELECT hash, translation FROM translations WHERE lang = ?1")?;
        let mut found = stmt.query([lang.code()])?;
        while let Some(row) = found.next()? {
            rows.push((row.get(0)?, row.get(1)?));
        }
    }

    let rules = match lang {
        Lang::Fr => fr::rules(),
        Lang::En => en::rules(),
        Lang::Ja => {
            println!("no fix rules for {}", lang.code());
            return Ok(());
        }
    };
    let mut changed: Vec<(String, String)> = Vec::new();
    for (hash, text) in &rows {
        let Some(source) = sources.get(hash) else {
            continue;
        };
        let new = match lang {
            Lang::En => en::apply(&rules, source, text),
            _ => fr::apply(&rules, source, text),
        };
        if new != *text {
            changed.push((hash.clone(), new));
        }
    }

    println!("{} {} rows, {} fixed", rows.len(), lang.code(), changed.len());
    if changed.is_empty() {
        return Ok(());
    }

    let tx = conn.transaction()?;
    {
        let mut stmt = tx
            .prepare("UPDATE translations SET translation = ?1 WHERE lang = ?2 AND hash = ?3")?;
        for (hash, new) in &changed {
            stmt.execute((new, lang.code(), hash))?;
        }
    }
    tx.commit()?;
    Ok(())
}
