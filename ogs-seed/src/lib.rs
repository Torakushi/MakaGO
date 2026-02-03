mod db;
mod http;
mod local;
mod models;
mod translate;

use std::sync::mpsc;
use std::sync::{Arc, Mutex};
use std::thread;
use std::time::Instant;

use models::{CollectionPage, PuzzleListPage};

use crate::{db::insert_puzzle, http::polite_fetch, models::PuzzleDetail};

const DB_NAME: &str = "puzzles.db";
const BASE_URL: &str = "https://online-go.com";
const REQUEST_PAGE_SIZE: u32 = 100;

const MIN_RATING: f64 = 3.0;
const MIN_VOTES: u32 = 20;

// stay polite!
const WORKERS: usize = 6;

// cache the collections, then fetch the good ones with a worker pool
pub fn run() -> Result<(), Box<dyn std::error::Error>> {
    run_with(true, true)
}

// refetch every puzzle, INSERT OR REPLACE refreshes the stored rows
pub fn run_recrawl() -> Result<(), Box<dyn std::error::Error>> {
    run_with(false, false)
}

pub fn run_with(
    with_local: bool,
    skip_existing: bool,
) -> Result<(), Box<dyn std::error::Error>> {
    let conn = db::open(DB_NAME)?;
    db::init_schema(&conn)?;

    if with_local {
        let local = local::import(&conn)?;
        eprintln!("{local} local puzzles imported");
    }

    let limiter = Arc::new(Mutex::new(Instant::now()));
    let client = http::build_client()?;
    let mut next = Some(format!(
        "{BASE_URL}/api/v1/puzzles/collections/?page_size={REQUEST_PAGE_SIZE}"
    ));
    let mut count = 0;
    let mut kept = 0;
    while let Some(url) = next {
        let body = http::polite_fetch(&limiter, &client, &url)?;
        let page: CollectionPage = serde_json::from_str(&body)?;

        let good: Vec<_> = page
            .results
            .into_iter()
            .filter(|c| c.rating >= MIN_RATING && c.rating_count >= MIN_VOTES)
            .collect();
        db::insert_collection(&conn, &good)?;

        count += REQUEST_PAGE_SIZE as usize;
        kept += good.len();
        let seen = count.min(page.count as usize);
        eprint!(
            "\r{seen}/{} collections ({:.1}%), {kept} kept",
            page.count,
            100.0 * seen as f64 / page.count as f64,
        );
        next = page.next;
    }
    eprintln!();

    let good_collections = db::good_collection_ids(&conn, MIN_RATING, MIN_VOTES)?;
    let existing = Arc::new(if skip_existing {
        db::existing_puzzle_ids(&conn)?
    } else {
        std::collections::HashSet::new()
    });
    if skip_existing {
        eprintln!(
            "{} good collections, {} puzzles already in db",
            good_collections.len(),
            existing.len()
        );
    } else {
        eprintln!(
            "{} good collections, refetching every puzzle",
            good_collections.len()
        );
    }

    // shared queue, workers pop one collection each
    let queue = Arc::new(Mutex::new(good_collections));
    let (tx, rx) = mpsc::channel::<(u32, PuzzleDetail)>();
    let mut handles = Vec::new();

    for _ in 0..WORKERS {
        let queue = Arc::clone(&queue);
        let existing = Arc::clone(&existing);
        let client = client.clone();
        let tx = tx.clone();
        let limiter = Arc::clone(&limiter);
        let handle = thread::spawn(move || {
            loop {
                let collection_id = {
                    let mut q = queue.lock().unwrap();
                    match q.pop() {
                        Some(id) => id,
                        None => break,
                    }
                };

                let puzzle_ids = match list_puzzle_ids(&limiter, &client, collection_id) {
                    Ok(ids) => ids,
                    Err(e) => {
                        eprintln!("list coll {collection_id}: {e}");
                        continue;
                    }
                };
                for puzzle_id in puzzle_ids {
                    if existing.contains(&puzzle_id) {
                        continue;
                    }
                    let url = format!("{BASE_URL}/api/v1/puzzles/{puzzle_id}");
                    let body = match polite_fetch(&limiter, &client, &url) {
                        Ok(b) => b,
                        Err(e) => {
                            eprintln!("fetch {puzzle_id}: {e}");
                            continue;
                        }
                    };

                    let detail: PuzzleDetail = match models::parse_puzzle_detail(&body) {
                        Ok(d) => d,
                        Err(e) => {
                            eprintln!("parse {puzzle_id}: {e}");
                            continue;
                        }
                    };

                    let _ = tx.send((collection_id, detail));
                }
            }
        });

        handles.push(handle);
    }

    // We only work with clone, don't forget to drop the original tx to avoid deadlock
    drop(tx);

    let total = db::expected_puzzle_count(&conn, MIN_RATING, MIN_VOTES)?
        .saturating_sub(existing.len());
    let started = Instant::now();
    let mut stored = 0;
    for (collection_id, puzzle_detail) in rx {
        insert_puzzle(&conn, &puzzle_detail, collection_id)?;
        stored += 1;
        eprint!(
            "\r{stored}/{total} puzzles ({:.1}%), {} elapsed, ~{} left   ",
            (100.0 * stored as f64 / total.max(1) as f64).min(100.0),
            translate::short_duration(started.elapsed()),
            translate::short_duration(translate::eta(started.elapsed(), stored, total)),
        );
    }
    eprintln!();

    for h in handles {
        let _ = h.join();
    }

    Ok(())
}

pub fn run_local_only() -> Result<(), Box<dyn std::error::Error>> {
    let conn = db::open(DB_NAME)?;
    db::init_schema(&conn)?;
    let local = local::import(&conn)?;
    eprintln!("{local} local puzzles imported");
    Ok(())
}

// follows the pagination to the end
fn list_puzzle_ids(
    limiter: &Mutex<Instant>,
    client: &reqwest::blocking::Client,
    collection_id: u32,
) -> Result<Vec<u32>, Box<dyn std::error::Error>> {
    let mut next = Some(format!(
        "{BASE_URL}/api/v1/puzzles/?collection={collection_id}&page_size={REQUEST_PAGE_SIZE}"
    ));

    let mut ids = Vec::new();
    while let Some(url) = next {
        let body = http::polite_fetch(limiter, client, &url)?;
        let page: PuzzleListPage = serde_json::from_str(&body)?;
        ids.extend(page.results.iter().map(|s| s.id));

        next = page.next;
    }

    Ok(ids)
}

// see src/translate/README.md
pub fn run_translation(lang: &str) -> Result<(), Box<dyn std::error::Error>> {
    let mut conn = db::open(DB_NAME)?;
    translate::run(&mut conn, lang)?;
    Ok(())
}

// the repair rules alone, translate already runs them at the end
pub fn run_fix(lang: &str) -> Result<(), Box<dyn std::error::Error>> {
    use std::str::FromStr;
    let mut conn = db::open(DB_NAME)?;
    translate::fix::run(&mut conn, translate::Lang::from_str(lang)?)
}

// the guards replayed over the stored rows, read-only
pub fn run_lint(lang: &str) -> Result<(), Box<dyn std::error::Error>> {
    use std::str::FromStr;
    let conn = db::open(DB_NAME)?;
    translate::lint::run(&conn, translate::Lang::from_str(lang)?)
}

// exports one language as a gz pack for the release
pub fn run_export_pack(lang: &str) -> Result<(), Box<dyn std::error::Error>> {
    translate::pack::export(DB_NAME, lang)
}

// the apk db: everything except the pack languages
pub fn run_vendor() -> Result<(), Box<dyn std::error::Error>> {
    translate::pack::vendor(DB_NAME)
}
