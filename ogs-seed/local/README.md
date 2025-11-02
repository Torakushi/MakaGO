# My tutorial puzzles

These are Go tutorial puzzles I made by hand for MakaGO: capturing stones,
ladders, nets, life and death, and so on. One json file is one collection.
They go in `puzzles.db` with `cargo run -- local` in `ogs-seed/` (a full
`cargo run` also does it).

These files are the source. Edit them here.

A puzzle goes in only once it is proven: the good move must work, and every
bad move must fail against the best answers, not only against the line I had
in mind. I check that with solvers I keep in another repo, `tsumego-tools`,
which is not public for now. Ask me and I publish it. They run on another
engine, and that is the point: they caught a seki of mine that looked fine one
move deep and died two moves later.

Three rules I learned the hard way:

- one answer only. If a second move also solves the puzzle, the app says wrong
  while the player is right. Watch out for a capture that already works.
- the note must say what the tree really shows. "White escapes" is false if
  White only gains one move and dies anyway.
- read one move further than needed. A shape that lives after the first
  throw-in can still die to the second one.

The puzzles are my own work, © Torakushi, under CC BY-NC-SA 4.0 (see LICENSE).
That is only for these tutorial puzzles, not for the code (GPLv3) and not for
the OGS puzzles (those belong to their authors).

## Ids

I keep tutorial ids at 900000000 and above so they never clash with OGS ids.
File `NN_topic.json` uses collection id `9000000NN` and puzzle ids
`9000NN001`, `9000NN002`, and so on (so collection 01 owns 900001001 up to
900001999). Ids must stay under 4294967295, they are u32.

## File format

```json
{
  "collection": {"id": 900000001, "name": "[MakaGO] Topic", "rating": 5.0},
  "puzzles": [
    {
      "id": 900001001,
      "name": "Short title",
      "rank": 0,
      "description": "What the player must do.",
      "width": 9, "height": 9,
      "initial_player": "black",
      "initial_state": {"black": "cbdb", "white": "cc"},
      "move_tree": {"x": -1, "y": -1, "branches": [
        {"x": 2, "y": 3, "correct_answer": true, "text": "Good, this works."},
        {"x": 3, "y": 3, "wrong_answer": true, "text": "No, white escapes."}
      ]}
    }
  ]
}
```

- `x` is the column from the left (0 first), `y` is the row from the top
  (0 first). `initial_state` uses sgf letters, column then row: `a` is 0, so
  `"cb"` means x2 y1.
- the `move_tree` root is `x:-1, y:-1`, the start. Depth 1 branches are the
  first moves of the player, then it takes turns.
- `correct_answer` is the good move that ends the line. `wrong_answer` is a bad
  move of the player. Its children, if it has some, show white punishing it.
- `text` is the note shown to the player. Every first move has one. Notes on
  bad moves say why they are bad.
- `rank` is the OGS level, 0 to 38, where 0 is 30k and the easiest. Beginner
  puzzles are 9x9.
- collection names carry the `[MakaGO]` prefix, so they are easy to tell from
  the OGS ones.
