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

## Release

The version is not kept in pubspec. I set it when I build, so nothing needs a
commit or a pull request per release:

```sh
V=1.0.0-beta.1
cd app
flutter build apk --release --target-platform android-arm64 \
  --build-name=$V --build-number=$(git rev-list --count HEAD)
cp build/app/outputs/flutter-apk/app-release.apk \
  build/app/outputs/flutter-apk/makago-$V-arm64.apk
gh release create v$V \
  build/app/outputs/flutter-apk/makago-$V-arm64.apk \
  --title "MakaGO $V" --prerelease
```

The build is signed with my key because key.properties lives on my machine.
Publishing the release runs the workflow that checks the apk is signed with my
key, has no INTERNET, and writes its sha-256 into the notes.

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
also check the download did not get corrupted.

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
