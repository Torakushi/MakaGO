// no arg: crawl + local. "local": local only. "crawl": crawl only.
// "recrawl": refetch every puzzle, refreshes the stored rows.
// "translate <lang>": fill the translations table for that language.
// "fix <lang>": the repair rules alone (translate already runs them).
// "lint <lang>": the guards replayed over the stored rows, read-only.
// "export-pack <lang>": one language as a release pack file.
// "vendor": the apk db, embedded languages only.
fn main() -> Result<(), Box<dyn std::error::Error>> {
    match std::env::args().nth(1).as_deref() {
        Some("local") => ogs_seed::run_local_only(),
        Some("crawl") => ogs_seed::run_with(false, true),
        Some("recrawl") => ogs_seed::run_recrawl(),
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
        Some("lint") => {
            let lang = std::env::args()
                .nth(2)
                .ok_or("usage: ogs-seed lint <lang>")?;
            ogs_seed::run_lint(&lang)
        }
        Some("export-pack") => {
            let lang = std::env::args()
                .nth(2)
                .ok_or("usage: ogs-seed export-pack <lang>")?;
            ogs_seed::run_export_pack(&lang)
        }
        Some("vendor") => ogs_seed::run_vendor(),
        _ => ogs_seed::run(),
    }
}
