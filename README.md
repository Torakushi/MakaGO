# MakaGO

[![ci](https://github.com/Torakushi/MakaGO/actions/workflows/ci.yml/badge.svg)](https://github.com/Torakushi/MakaGO/actions/workflows/ci.yml)
[![OpenSSF Scorecard](https://api.scorecard.dev/projects/github.com/Torakushi/MakaGO/badge)](https://scorecard.dev/viewer/?uri=github.com/Torakushi/MakaGO)
[![license](https://img.shields.io/badge/license-GPL--3.0-blue)](LICENSE)
[![release](https://img.shields.io/github/v/release/Torakushi/MakaGO?include_prereleases)](https://github.com/Torakushi/MakaGO/releases)

Tsumego on my phone, offline, no account, no ads: go life and death problems
with the progress kept on the device. I wanted that and could not find it, so
here it is.

- `app/`: the flutter app, goban painted by hand, puzzle engine on the OGS move
  trees.
- `ogs-seed/`: rust crawler that downloads the puzzles from online-go.com into
  a sqlite file.

## What it does

- 26k puzzles crawled once from online-go.com, by collection and by level
- Quick Play: sessions of ten around your level, only the first try of a
  puzzle moves your rating. The rating is on the OGS scale so it reads ~12k
- ranks on OGS are typed by the puzzle authors and a quarter of the pool
  never left the default, so lots of them lie. The app learns the real
  difficulty from your results, a "25k" that beats you every time slowly
  stops being served as a 25k
- training mode plays the same puzzles without touching the rating, and
  there are three dailies a day
- wrong move: the app plays the refutation if it knows one, so you see why,
  then the board is a sandbox and you play both colors
- hint halves the rating gain. Show solution replays the line move by move
- collections with search, filters, favorites, solved ticks
- Learn: 12 tutorials I wrote for the app, and a small go lexicon
- stats, spaced repetition after a week, backup export and import
- free board, chinese and japanese scoring
- on the free board, an offline KataGo can analyse the position (who leads,
  best moves, marking the dead stones at the end) and Maka can play you. She
  starts around your level and adjusts after every game. The engine is in the
  app, its neural network is a 3.7 MB file you download once from the releases
  page and import, so the app still asks for no network permission
- english and french, more languages as packs on the release page
- Maka the border collie lives under the goban :) you can turn her off

## What I want to build next

No date on any of this, it is a side project.

- a weakness profile: success rate by problem type in the stats, and a Quick
  Play option that serves more of what you fail
- blitz sessions, ten problems on a short clock, outside ranked
- maybe a blind reading mode, you play the whole line and your stones only
  show at the end
- handicap stones against Maka, once real games say whether she needs them
- Maka on the tsumego side too, she only plays the free board for now

## Build

```sh
cd app
flutter test
flutter build apk --release --target-platform android-arm64
```

arm64 only. The apk carries the puzzle database, so the app works with the
plane mode on.

The analysis engine is not committed, `tools/build-katago.sh` compiles it from
the KataGo source into the app before the build. It needs the android NDK and
the eigen headers, and it skips itself once built. How Maka's playing strength
was measured is in `tools/calibration/`.

## Release

Two steps, through a pull request:

```sh
./release.sh open 1.0.1
# merge the release PR once ci is green, then
./release.sh publish 1.0.1 notes.md
```

open bumps the version in pubspec and opens the PR, this way ci runs on the
code that ships. publish builds the arm64 apk, pushes a signed tag and makes
the github release: my notes, with the merged PRs appended below. The notes
file is not optional, without it nothing gets published. `--dry-run` builds
and pushes nothing. The build number follows the commit count, the script
refuses one that goes down.

The build runs on my machine because key.properties lives here, so nobody
else can cut a release :) publishing it runs the workflow that checks the apk
is signed with my key, has no INTERNET, and writes its sha-256 into the notes.

## The crawl

See `ogs-seed/README.md`. It is slow on purpose, about one request per second,
and it runs once.

Languages other than english and french ship as separate files on the release
page. You import them yourself, the app never downloads anything.

## Verify the apk

The apks on the GitHub releases page are signed with my key, always the same
one. Its certificate fingerprint is

    SHA-256  1fe2654ae8dcfb0edc9740daf30d1eadfefad9e9c07a606d45bcce4f8bbfb1aa

It never changes unless the key changes. Obtainium and Android refuse an update
whose signature does not match the one you first installed, so the only thing
to check by hand is the very first install: point AppVerifier at the installed
app and compare it to the fingerprint above, and you know the build is mine.
The sha-256 of each apk file is written in its release notes too, so you can
also check the download did not get corrupted. Each release also carries a
link to the VirusTotal report of its apk.

If you get MakaGO from F-Droid instead, this fingerprint does not apply. F-Droid
builds from source and signs with its own key, so an app from F-Droid and the
same app from the releases page cannot update each other.

## Licences

The code is GPL-3.0, plus one term: a fork must keep "Based on MakaGO by
Torakushi" in the notices it shows. The tutorials, the lexicon and Maka the dog
are CC BY-NC-SA 4.0.

The puzzles belong to their authors, the online-go.com users who made them. I
claim no rights on them, the db is here so nobody has to crawl twice. If you
are an author and you want yours out, open an issue and I remove it. More in
`LICENSES.md`.
