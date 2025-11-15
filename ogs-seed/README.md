# ogs-seed

Small rust crawler. It downloads go puzzles from [online-go.com](https://online-go.com) into a local sqlite file, `puzzles.db`. It lists all the puzzle collections, keeps the ones rated 3.0 or more with at least 20 votes, then downloads their puzzles. It waits about one second between requests, and backs off when the server answers 429 or 5xx. The db is for MakaGO, the tsumego app, which is not written yet.

This project is also my playground so don't be surprised if the code has too many comments or if some functions can be seen as overkill for their benefit :)

## Run

If you want to populate the DB yourself, feel free (but be patient)

```sh
cargo run              # crawl and fill puzzles.db
cargo run -- local     # only re-import the hand made tutorials
cargo test             # unit tests
```

## Translations

Puzzle comments are translated once, at db build time, so the app stays
offline. Needs [ollama](https://ollama.com) running with the base model:

```sh
ollama pull translategemma:27b
cargo run -- translate fr    # or ja
```

Translations go to the `translations` table, keyed by language and by the hash
of the source text, so a rerun only does what is missing. What a local model
gets wrong, and what fixed it, in [src/translate/README.md](src/translate/README.md).

## Data disclaimer

The puzzles in `puzzles.db` come from [online-go.com](https://online-go.com). They belong to their authors, the OGS users who made them. The db is here so you don't have to crawl yourself. If you are an author and you want your puzzle out, open an issue and I remove it.
