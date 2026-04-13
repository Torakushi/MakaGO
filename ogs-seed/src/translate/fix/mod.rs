// repairs on the stored rows, no model. One rule file per language
mod en;
mod fr;

use std::collections::HashMap;
use std::sync::LazyLock;

use regex::Regex;
use rusqlite::Connection;

use super::models::Lang;
use super::{norm, store};

// (source, translation) -> fixed translation
pub type Pass = fn(&str, &str) -> String;

// Ч is чёрные (black), Б is белые (white). The model writes them in latin
// letters, so "Ч.1" comes back as "C.1" or "C1" and the colour is lost
static RUSSIAN_MARKER: LazyLock<Regex> =
    LazyLock::new(|| Regex::new(r"([ЧБ])\.\s?([0-9]+|[A-ZА-Я])").unwrap());

pub(super) fn russian_colours(source: &str, text: &str, black: &str, white: &str) -> String {
    let mut fixed = text.to_string();
    for caps in RUSSIAN_MARKER.captures_iter(source) {
        let colour = if &caps[1] == "Ч" { black } else { white };
        let latin = if &caps[1] == "Ч" { "C" } else { "B" };
        let point = latin_point(&caps[2]);
        let mut wrongs = vec![format!("{latin}.{point}"), format!("{latin}{point}")];
        if latin == "C" {
            wrongs.push(format!("Ch.{point}"));
            wrongs.push(format!("Ch. {point}"));
        }
        for wrong in wrongs {
            let pattern = format!(r"\b{}\b", regex::escape(&wrong));
            let re = Regex::new(&pattern).unwrap();
            fixed = re
                .replace_all(&fixed, format!("{colour} {point}"))
                .into_owned();
        }
    }
    fixed
}

// the source writes its coordinates in cyrillic, the answer in latin
fn latin_point(point: &str) -> String {
    point
        .chars()
        .map(|c| match c {
            'А' => 'A',
            'В' => 'B',
            'С' => 'C',
            'Е' => 'E',
            'Н' => 'H',
            'К' => 'K',
            'М' => 'M',
            'О' => 'O',
            'Р' => 'P',
            'Т' => 'T',
            other => other,
        })
        .collect()
}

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

    let (rules, functions) = match lang {
        Lang::Fr => (fr::rules(), fr::FUNCTIONS),
        Lang::En => (en::rules(), en::FUNCTIONS),
        Lang::Ja => {
            println!("no fix rules for {}", lang.code());
            return Ok(());
        }
    };
    let mut counts = Vec::new();
    let mut changed: Vec<(String, String)> = Vec::new();
    for (hash, text) in &rows {
        let Some(source) = sources.get(hash) else {
            continue;
        };
        let new = apply(&rules, functions, source, text, &mut counts);
        if new != *text {
            changed.push((hash.clone(), new));
        }
    }

    println!(
        "{} {} rows, {} fixed",
        rows.len(),
        lang.code(),
        changed.len()
    );
    report_hits(&rules, functions, &counts);
    if changed.is_empty() {
        return Ok(());
    }

    let tx = conn.transaction()?;
    {
        let mut stmt =
            tx.prepare("UPDATE translations SET translation = ?1 WHERE lang = ?2 AND hash = ?3")?;
        for (hash, new) in &changed {
            stmt.execute((new, lang.code(), hash))?;
        }
    }
    tx.commit()?;
    Ok(())
}

// rules then passes. counts[i] = rows rewritten by rule i, the passes follow
pub fn apply(
    rules: &[(Regex, String)],
    functions: &[(&str, Pass)],
    source: &str,
    text: &str,
    counts: &mut Vec<usize>,
) -> String {
    counts.resize(rules.len() + functions.len(), 0);
    let mut new = text.to_string();
    for (nth, (pattern, repl)) in rules.iter().enumerate() {
        let out = pattern.replace_all(&new, repl.as_str()).into_owned();
        if out != new {
            counts[nth] += 1;
        }
        new = out;
    }
    for (nth, (_, pass)) in functions.iter().enumerate() {
        let out = pass(source, &new);
        if out != new {
            counts[rules.len() + nth] += 1;
        }
        new = out;
    }
    new
}

// a count that jumps means a new model habit or a rule too wide, the tests
// see neither
fn report_hits(rules: &[(Regex, String)], functions: &[(&str, Pass)], counts: &[usize]) {
    let labels = rules
        .iter()
        .map(|(pattern, _)| shortened(pattern.as_str()))
        .chain(functions.iter().map(|(label, _)| format!("fn {label}")));
    let mut hits: Vec<(usize, String)> = counts
        .iter()
        .copied()
        .zip(labels)
        .filter(|(n, _)| *n > 0)
        .collect();
    hits.sort_by_key(|(n, _)| std::cmp::Reverse(*n));
    for (n, rule) in hits {
        println!("{n:>6}  {rule}");
    }
}

fn shortened(pattern: &str) -> String {
    if pattern.chars().count() <= 60 {
        return pattern.to_string();
    }
    let cut: String = pattern.chars().take(57).collect();
    format!("{cut}...")
}
