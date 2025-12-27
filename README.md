# MakaGO

Tsumego on my phone, offline, no account, no ads: go life and death problems
with the progress kept on the device. I wanted that and could not find it, so
here it is.

- `app/`: the flutter app, goban painted by hand, puzzle engine on the OGS move
  trees.
- `ogs-seed/`: rust crawler that downloads the puzzles from online-go.com into
  a sqlite file.

## Build

```sh
cd app
flutter test
flutter build apk --release --target-platform android-arm64
```

arm64 only. The apk carries the puzzle database, so the app works with the
plane mode on.

## The crawl

See `ogs-seed/README.md`. It is slow on purpose, about one request per second,
and it runs once.

The puzzles belong to their authors, the online-go.com users who made them. I
claim no rights on them, the db is here so nobody has to crawl twice. If you
are an author and you want yours out, open an issue and I remove it.
