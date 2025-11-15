// no arg: crawl + local. "local": local only. "crawl": crawl only.
// "translate <lang>": fill the translations table for that language.
// "fix <lang>": the repair rules alone (translate already runs them).
fn main() -> Result<(), Box<dyn std::error::Error>> {
    match std::env::args().nth(1).as_deref() {
        Some("local") => ogs_seed::run_local_only(),
        Some("crawl") => ogs_seed::run_with(false),
        Some("translate") => {
            let lang = std::env::args()
                .nth(2)
                .ok_or("usage: ogs-seed translate <lang>")?;
            ogs_seed::run_translation(&lang)
        }
        Some("fix") => {
            let lang = std::env::args()
                .nth(2)
                .ok_or("usage: ogs-seed fix <lang>")?;
            ogs_seed::run_fix(&lang)
        }
        _ => ogs_seed::run(),
    }
}
