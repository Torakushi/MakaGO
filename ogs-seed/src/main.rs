// entry point: crawl ogs and fill the db
fn main() -> Result<(), Box<dyn std::error::Error>> {
    ogs_seed::run()
}
