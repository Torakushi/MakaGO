# MakaGO app

The flutter app. Read the [root README](../README.md) first.

```sh
flutter test
flutter analyze
flutter build apk --release --target-platform android-arm64
flutter run                    # on a plugged phone
```

- `lib/goban/`: the board, painted with a CustomPainter.
- `lib/engine/`: move tree parsing and the puzzle engine.
- `lib/data/`: the two databases, puzzles (read only, from the assets) and user
  (progress and rating, on the phone).
- `lib/domain/`: rating and puzzle picking.
- `lib/screens/`: the screens.

Tests run on a small fake database (`test/fixtures/test_db.dart`), never on the
real one.
