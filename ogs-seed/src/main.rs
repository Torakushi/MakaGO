// no arg: crawl + local. "local": local only. "crawl": crawl only.
fn main() -> Result<(), Box<dyn std::error::Error>> {
    match std::env::args().nth(1).as_deref() {
        Some("local") => ogs_seed::run_local_only(),
        Some("crawl") => ogs_seed::run_with(false),
        _ => ogs_seed::run(),
    }
}
