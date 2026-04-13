// the guards replayed over the stored rows, read only. What an older run let
// in shows up here
use std::collections::HashMap;

use rusqlite::Connection;

use super::models::Lang;
use super::{guard, norm, store};

pub fn run(conn: &Connection, lang: Lang) -> Result<(), Box<dyn std::error::Error>> {
    let mut sources: HashMap<String, String> = HashMap::new();
    for text in store::collect_source_texts(conn)? {
        sources.insert(norm::hash(&text), text);
    }

    let mut rows: Vec<(i64, String, String)> = Vec::new();
    {
        let mut stmt =
            conn.prepare("SELECT rowid, hash, translation FROM translations WHERE lang = ?1")?;
        let mut found = stmt.query([lang.code()])?;
        while let Some(row) = found.next()? {
            rows.push((row.get(0)?, row.get(1)?, row.get(2)?));
        }
    }

    // the reason names match drops-<lang>.log
    type Check = fn(Lang, &str, &str) -> bool;
    const CHECKS: [(&str, Check); 6] = [
        ("wrong language", |lang, _, answer| {
            guard::wrong_language(lang, answer)
        }),
        ("wrong register", |lang, _, answer| {
            guard::wrong_register(lang, answer)
        }),
        ("lost url or coordinate", |_, source, answer| {
            guard::lost_invariants(source, answer)
        }),
        ("lost a go term", guard::lost_term),
        ("echoes the example", guard::echoes_the_example),
        ("paragraph breaks lost", |_, source, answer| {
            source.contains("\n\n") && !answer.contains("\n\n")
        }),
    ];

    let mut orphans: Vec<(i64, &str)> = Vec::new();
    let mut found: Vec<(&str, Vec<(i64, &str)>)> = CHECKS
        .iter()
        .map(|(reason, _)| (*reason, Vec::new()))
        .collect();
    // harmless, the app shows the same text either way. Counted apart
    let mut identical = 0usize;

    for (rowid, hash, answer) in &rows {
        let Some(source) = sources.get(hash) else {
            orphans.push((*rowid, answer));
            continue;
        };
        for ((_, check), (_, flagged)) in CHECKS.iter().zip(found.iter_mut()) {
            if check(lang, source, answer) {
                flagged.push((*rowid, answer));
            }
        }
        if answer == source {
            identical += 1;
        }
    }
    found.insert(0, ("orphan (source gone from puzzles)", orphans));

    let total: usize = found.iter().map(|(_, rows)| rows.len()).sum();
    println!("{} {} rows, {} flagged", rows.len(), lang.code(), total);
    for (reason, flagged) in &found {
        if flagged.is_empty() {
            continue;
        }
        println!("{:>6}  {reason}", flagged.len());
        for (rowid, answer) in flagged.iter().take(5) {
            println!("        #{rowid} {}", excerpt(answer));
        }
    }
    if identical > 0 {
        println!("{identical:>6}  identical to its source (harmless, not counted)");
    }
    Ok(())
}

fn excerpt(text: &str) -> String {
    let one_line = text.replace('\n', " / ");
    if one_line.chars().count() <= 80 {
        return one_line;
    }
    let cut: String = one_line.chars().take(77).collect();
    format!("{cut}...")
}
