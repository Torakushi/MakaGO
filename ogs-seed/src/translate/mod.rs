pub mod fix;
mod guard;
pub mod lint;
mod models;
mod norm;
mod ollama;
pub mod pack;
mod store;

use std::collections::HashMap;
use std::str::FromStr;
use std::sync::{Arc, Mutex, mpsc};
use std::thread;
use std::time::{Duration, Instant};

use rusqlite::Connection;

use crate::translate::guard::{
    echoes_the_example, in_target_language, lost_invariants, lost_term, nothing_to_translate,
    wrong_language, wrong_register,
};
pub use crate::translate::models::Lang;

type Batch = Vec<(String, String)>;
type Reply = (usize, Result<(Batch, Vec<Drop>), String>);

// refused answer, goes to drops-<lang>.log with its reason
struct Drop {
    reason: &'static str,
    source: String,
    answer: String,
}

const BATCH: usize = 30;

// long batches overflow the context and the model loses the rules
const BATCH_CHARS: usize = 6000;

// keep it at the OLLAMA_NUM_PARALLEL of the server. With the default context
// the machine swaps: OLLAMA_CONTEXT_LENGTH=8192 OLLAMA_KV_CACHE_TYPE=q8_0
const WORKERS: usize = 4;

pub fn run(conn: &mut Connection, lang: &str) -> Result<(), Box<dyn std::error::Error>> {
    let lang = Lang::from_str(lang)?;

    let client = ollama::create_ollama_client()?;
    ollama::health_check(&client)?;

    store::init_schema(conn)?;

    let texts = store::collect_source_texts(conn)?;
    let done = store::existing_hashes(conn, lang.code())?;

    // nothing to send, so no row and the app shows the source
    let all = texts.len();
    let mut already_there = 0;
    let mut untranslatable = 0;
    let mut foreign = Vec::new();
    for text in texts {
        if in_target_language(lang, &text) {
            already_there += 1;
        } else if nothing_to_translate(&text) {
            untranslatable += 1;
        } else {
            foreign.push(text);
        }
    }

    let todo: Batch = foreign
        .into_iter()
        .map(|text| (norm::hash(&text), text))
        .filter(|(hash, _)| !done.contains(hash))
        .collect();

    eprintln!(
        "{all} unique texts: {already_there} already in {}, {untranslatable} with nothing to translate, {} translated before, {} to go",
        lang.name(),
        done.len(),
        todo.len()
    );

    let total = todo.len();
    let started = Instant::now();

    // db stays on this thread, a Connection cannot be shared
    let queue: Arc<Mutex<Vec<Batch>>> =
        Arc::new(Mutex::new(batches(todo).into_iter().rev().collect()));
    let (tx, rx) = mpsc::channel::<Reply>();
    let mut handles = Vec::new();

    for _ in 0..WORKERS {
        let queue = Arc::clone(&queue);
        let client = client.clone();
        let tx = tx.clone();
        handles.push(thread::spawn(move || {
            loop {
                let Some(chunk) = queue.lock().unwrap().pop() else {
                    break;
                };
                let batch: Vec<String> = chunk.iter().map(|(_, text)| text.clone()).collect();
                let result = match ollama::translate_batch(&client, lang, &batch) {
                    Ok(answer) => {
                        let answers = ollama::parse_numbered(&answer);
                        if ollama::renumbered(&answers, chunk.len()) {
                            Err(format!(
                                "{} answers for {} items, numbered 1..{}: renumbered",
                                answers.len(),
                                chunk.len(),
                                answers.len()
                            ))
                        } else {
                            Ok(pair(lang, &chunk, &answers))
                        }
                    }
                    Err(e) => Err(e.to_string()),
                };
                let _ = tx.send((chunk.len(), result));
            }
        }));
    }

    // this sender would keep rx alive
    drop(tx);

    let mut stored = 0;
    let mut unanswered = 0;
    let mut dropped = 0;
    let mut failed = 0;
    let mut processed = 0;
    let mut drops = Vec::new();

    for (asked, result) in rx {
        match result {
            Ok((pairs, bad)) => {
                unanswered += asked - pairs.len() - bad.len();
                dropped += bad.len();
                drops.extend(bad);
                store::insert(conn, lang.code(), &pairs)?;
                stored += pairs.len();
            }
            Err(e) => {
                eprintln!("\nbatch failed, retry it on the next run: {e}");
                failed += asked;
            }
        }

        processed += asked;
        eprint!(
            "\r{processed}/{total} ({:.1}%) {} elapsed, ~{} left, {stored} stored, {unanswered} unanswered, {dropped} dropped, {failed} failed   ",
            100.0 * processed as f64 / total as f64,
            short_duration(started.elapsed()),
            short_duration(eta(started.elapsed(), processed, total)),
        );
    }

    for h in handles {
        let _ = h.join();
    }

    eprintln!(
        "\ndone in {}: {stored} translated, {unanswered} unanswered, {dropped} dropped by the language guard, {failed} in failed batches",
        short_duration(started.elapsed())
    );
    if !drops.is_empty() {
        write_drops(lang, &drops)?;
    }

    fix::run(conn, lang)
}

// short texts translate to themselves ("Impossible.", "Sabaki."). A long one
// untouched means the rules are gone
fn is_short(text: &str) -> bool {
    text.split_whitespace().count() < 4 && text.chars().count() < 24
}

// cut on BATCH items or BATCH_CHARS, first one wins. A long text goes alone
fn batches(todo: Batch) -> Vec<Batch> {
    let mut out: Vec<Batch> = Vec::new();
    let mut current: Batch = Vec::new();
    let mut chars = 0;

    for (hash, text) in todo {
        let len = text.chars().count();
        if !current.is_empty() && (current.len() >= BATCH || chars + len > BATCH_CHARS) {
            out.push(current.clone());
            current.clear();
            chars = 0;
        }
        chars += len;
        current.push((hash, text));
    }
    if !current.is_empty() {
        out.push(current);
    }
    out
}

pub(crate) fn eta(elapsed: Duration, done: usize, total: usize) -> Duration {
    if done == 0 {
        return Duration::ZERO;
    }
    elapsed.mul_f64(total.saturating_sub(done) as f64 / done as f64)
}

pub(crate) fn short_duration(d: Duration) -> String {
    let secs = d.as_secs();
    match (secs / 3600, (secs % 3600) / 60, secs % 60) {
        (0, 0, s) => format!("{s}s"),
        (0, m, s) => format!("{m}m{s:02}"),
        (h, m, _) => format!("{h}h{m:02}"),
    }
}

// answer N goes with text N-1 of the chunk, plus how many the guard refused
fn pair(
    lang: Lang,
    chunk: &[(String, String)],
    answers: &HashMap<usize, String>,
) -> (Batch, Vec<Drop>) {
    let mut pairs = Batch::new();
    let mut drops = Vec::new();

    for (i, (hash, text)) in chunk.iter().enumerate() {
        let Some(answer) = answers.get(&(i + 1)) else {
            continue;
        };
        let translation = answer.trim();
        if translation.is_empty() {
            continue;
        }

        let reason = if translation == text.as_str() && !is_short(text) {
            Some("identical to source")
        } else if wrong_language(lang, translation) {
            Some("wrong language")
        } else if wrong_register(lang, translation) {
            Some("wrong register")
        } else if echoes_the_example(lang, text, translation) {
            Some("echoed the example")
        } else if lost_invariants(text, translation) {
            Some("lost a url or a coordinate")
        } else if lost_term(lang, text, translation) {
            Some("lost a go term")
        } else {
            None
        };

        if let Some(reason) = reason {
            drops.push(Drop {
                reason,
                source: text.clone(),
                answer: translation.to_string(),
            });
            continue;
        }
        pairs.push((hash.clone(), translation.to_string()));
    }
    (pairs, drops)
}

fn write_drops(lang: Lang, drops: &[Drop]) -> std::io::Result<()> {
    use std::io::Write;
    let path = format!("drops-{}.log", lang.code());
    let mut f = std::fs::File::create(&path)?;
    for d in drops {
        writeln!(
            f,
            "{}\n  src {:?}\n  got {:?}\n",
            d.reason, d.source, d.answer
        )?;
    }
    eprintln!("{} refused answers written to {path}", drops.len());
    Ok(())
}

#[cfg(test)]
mod tests {
    use super::*;

    fn chunk() -> Vec<(String, String)> {
        vec![
            ("hash_a".to_string(), "WRONG!".to_string()),
            ("hash_b".to_string(), "Ko threat".to_string()),
            ("hash_c".to_string(), "Black to live".to_string()),
        ]
    }

    fn answers(pairs: &[(usize, &str)]) -> HashMap<usize, String> {
        pairs.iter().map(|(n, t)| (*n, t.to_string())).collect()
    }

    #[test]
    fn duration_stays_short_to_read() {
        assert_eq!(short_duration(Duration::from_secs(9)), "9s");
        assert_eq!(short_duration(Duration::from_secs(65)), "1m05");
        assert_eq!(short_duration(Duration::from_secs(3_600)), "1h00");
        assert_eq!(short_duration(Duration::from_secs(13_930)), "3h52");
    }

    #[test]
    fn eta_scales_on_what_is_left() {
        let ten_min = Duration::from_secs(600);
        assert_eq!(eta(ten_min, 100, 200), ten_min);
        assert_eq!(eta(ten_min, 100, 400), Duration::from_secs(1800));
        assert_eq!(eta(ten_min, 0, 400), Duration::ZERO);
        assert_eq!(eta(ten_min, 400, 400), Duration::ZERO);
        // a crawl can store more than the collections announced
        assert_eq!(eta(ten_min, 5, 0), Duration::ZERO);
    }

    #[test]
    fn pairs_every_answer_with_its_hash() {
        let (got, dropped) = pair(
            Lang::Fr,
            &chunk(),
            &answers(&[(1, "FAUX !"), (2, "Menace de ko"), (3, "Noir doit vivre")]),
        );

        assert_eq!(
            got,
            [
                ("hash_a".to_string(), "FAUX !".to_string()),
                ("hash_b".to_string(), "Menace de ko".to_string()),
                ("hash_c".to_string(), "Noir doit vivre".to_string()),
            ]
        );
        assert_eq!(dropped.len(), 0);
    }

    #[test]
    fn a_missing_answer_does_not_shift_the_others() {
        let (got, dropped) = pair(
            Lang::Fr,
            &chunk(),
            &answers(&[(1, "FAUX !"), (3, "Noir doit vivre")]),
        );

        assert_eq!(
            got,
            [
                ("hash_a".to_string(), "FAUX !".to_string()),
                ("hash_c".to_string(), "Noir doit vivre".to_string()),
            ]
        );
        assert_eq!(dropped.len(), 0);
    }

    #[test]
    fn blank_translations_are_dropped() {
        let (got, dropped) = pair(
            Lang::Fr,
            &chunk(),
            &answers(&[(1, "  "), (2, "Menace de ko")]),
        );
        assert_eq!(got, [("hash_b".to_string(), "Menace de ko".to_string())]);
        assert_eq!(dropped.len(), 0);
    }

    #[test]
    fn guard_drops_are_counted_apart() {
        let (got, dropped) = pair(
            Lang::Fr,
            &chunk(),
            &answers(&[(1, "Kill the group!"), (3, "Noir doit vivre")]),
        );
        assert_eq!(got, [("hash_c".to_string(), "Noir doit vivre".to_string())]);
        assert_eq!(dropped.len(), 1);
    }

    fn item(n: usize, chars: usize) -> (String, String) {
        (format!("h{n}"), "x".repeat(chars))
    }

    #[test]
    fn batches_cut_on_items_or_on_characters() {
        // short texts: the item count decides
        let short: Batch = (0..70).map(|n| item(n, 10)).collect();
        let got = batches(short);
        assert_eq!(got.len(), 3);
        assert_eq!(got[0].len(), BATCH);
        assert_eq!(got[2].len(), 10);

        // long texts: the character budget decides first
        let long: Batch = (0..10).map(|n| item(n, 2000)).collect();
        let got = batches(long);
        assert!(
            got.iter().all(|b| b.len() <= 3),
            "{:?}",
            got.iter().map(Vec::len).collect::<Vec<_>>()
        );
        assert_eq!(got.iter().map(Vec::len).sum::<usize>(), 10);
    }

    #[test]
    fn a_text_bigger_than_the_budget_goes_alone() {
        let got = batches(vec![item(1, 20_000), item(2, 10)]);
        assert_eq!(got.len(), 2);
        assert_eq!(got[0].len(), 1);
    }

    #[test]
    fn an_identical_answer_to_a_french_source_is_kept() {
        // "Impossible." translates to itself, the model did not copy the source
        let chunk = vec![("h1".to_string(), "Impossible.".to_string())];
        let (got, drops) = pair(Lang::Fr, &chunk, &answers(&[(1, "Impossible.")]));
        assert_eq!(got, [("h1".to_string(), "Impossible.".to_string())]);
        assert!(drops.is_empty());
    }

    #[test]
    fn an_untranslated_copy_is_dropped() {
        let echoed = "Correct. White has turned it into a false eye, \
                      forcing Black to fill in.";
        let chunk = vec![("h1".to_string(), echoed.to_string())];
        let (got, dropped) = pair(Lang::Fr, &chunk, &answers(&[(1, echoed)]));
        assert!(got.is_empty());
        assert_eq!(dropped.len(), 1);
    }

    #[test]
    fn a_real_translation_is_never_dropped() {
        let chunk = vec![("h1".to_string(), "White is dead".to_string())];
        let (got, _) = pair(Lang::Fr, &chunk, &answers(&[(1, "Le blanc est mort")]));
        assert_eq!(got, [("h1".to_string(), "Le blanc est mort".to_string())]);
    }

    #[test]
    fn an_extra_answer_is_ignored() {
        let (got, _) = pair(
            Lang::Fr,
            &chunk(),
            &answers(&[(1, "FAUX !"), (9, "hors sujet")]),
        );
        assert_eq!(got, [("hash_a".to_string(), "FAUX !".to_string())]);
    }
}
