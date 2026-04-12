# MakaGO

Tsumego on my phone, offline, no account, no ads: go life and death problems
with the progress kept on the device. I wanted that and could not find it, so
here it is.

- `app/`: the flutter app, goban painted by hand, puzzle engine on the OGS move
  trees.
- `ogs-seed/`: rust crawler that downloads the puzzles from online-go.com into
  a sqlite file.

## What it does

- 26k puzzles from online-go.com, by collection and by level
- Quick Play picks puzzles at your level and moves your rating
- 12 collections of tutorials I made myself, and a go lexicon
- stats, spaced repetition, solved or not per puzzle
- free board with chinese and japanese scoring
- english and french, interface and puzzle texts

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

Languages other than english and french ship as separate files on the release
page. You import them yourself, the app never downloads anything.

## Licences

The code is GPL-3.0, plus one term: a fork must keep "Based on MakaGO by
Torakushi" in the notices it shows. The tutorials, the lexicon and Maka the dog
are CC BY-NC-SA 4.0.

The puzzles belong to their authors, the online-go.com users who made them. I
claim no rights on them, the db is here so nobody has to crawl twice. If you
are an author and you want yours out, open an issue and I remove it. More in
`LICENSES.md`.
