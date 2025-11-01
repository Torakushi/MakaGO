# MakaGO

Tsumego on my phone, offline, no account, no ads: go life and death problems
with the progress kept on the device. I wanted that and could not find it, so
here it is.

The app is not written yet. For now there is only the part that builds its
puzzle database.

- `ogs-seed/`: rust crawler that downloads the puzzles from online-go.com into
  a sqlite file.
- `app/`: the flutter app, later.

## The crawl

See `ogs-seed/README.md`. It is slow on purpose, about one request per second,
and it runs once.

The puzzles belong to their authors, the online-go.com users who made them. I
claim no rights on them, the db is here so nobody has to crawl twice. If you
are an author and you want yours out, open an issue and I remove it.
