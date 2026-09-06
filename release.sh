#!/bin/sh
# release in two steps, through a pull request:
#
#   ./release.sh open 1.0.1              opens the release PR, a pubspec bump
#   ./release.sh publish 1.0.1 notes.md  after the merge: tag, build, publish
#
# publish takes --dry-run to build without pushing anything.
set -e

CMD=${1:-}
V=${2:-}
[ -n "$CMD" ] && [ -n "$V" ] || {
  echo "usage: ./release.sh open <version> | publish <version> <notes.md> [--dry-run]"
  exit 1
}

on_main_and_clean() {
  [ "$(git branch --show-current)" = "main" ] || { echo "not on main"; exit 1; }
  [ -z "$(git status --porcelain -uno)" ] || { echo "tree not clean"; exit 1; }
  git fetch -q origin main
}

case "$CMD" in
open)
  on_main_and_clean
  [ "$(git rev-parse HEAD)" = "$(git rev-parse origin/main)" ] || {
    echo "main is not origin/main, pull first"; exit 1; }
  git rev-parse "v$V" >/dev/null 2>&1 && { echo "tag v$V exists"; exit 1; }

  # +1 for the squash merge commit. Android wants a growing version code
  N=$(( $(git rev-list --count HEAD) + 1 ))
  LAST=$(git tag -l 'v*' --sort=-creatordate | head -1)
  if [ -n "$LAST" ]; then
    PREV=$(git show "$LAST:app/pubspec.yaml" \
      | sed -n 's/^version: [^+]*+\([0-9]*\).*/\1/p')
    [ "$N" -gt "${PREV:-0}" ] || {
      echo "version code $N does not grow above $LAST (+$PREV)"; exit 1; }
  fi

  # a failed run must not leave the release branch behind
  cleanup() {
    if [ $? -ne 0 ]; then
      git checkout -q main 2>/dev/null || true
      git branch -qD "release-$V" 2>/dev/null || true
    fi
  }
  trap cleanup EXIT

  git checkout -qb "release-$V"
  sed -i.bak "s/^version: .*/version: $V+$N/" app/pubspec.yaml
  rm app/pubspec.yaml.bak
  git commit -qam "Release $V"
  git push -qu origin "release-$V"
  gh pr create --title "Release $V" --body "Version bump to $V+$N."
  git checkout -q main
  echo "merge the PR once ci is green, then: ./release.sh publish $V <notes.md>"
  ;;

publish)
  NOTES=""
  DRY=0
  for arg in "$3" "$4"; do
    case "$arg" in
      --dry-run) DRY=1 ;;
      "") ;;
      *) NOTES="$arg" ;;
    esac
  done
  # the notes are written by hand, no generated release text
  if [ "$DRY" != "1" ]; then
    [ -n "$NOTES" ] && [ -f "$NOTES" ] || { echo "notes file required"; exit 1; }
  fi
  on_main_and_clean
  git pull -q --ff-only
  grep -q "^version: $V+" app/pubspec.yaml || {
    echo "main does not carry $V, merge the release PR first"; exit 1; }
  git rev-parse "v$V" >/dev/null 2>&1 && { echo "tag v$V exists"; exit 1; }

  ./tools/build-katago.sh
  (cd app && flutter build apk --release --target-platform android-arm64)
  APK="app/build/app/outputs/flutter-apk/makago-$V-arm64.apk"
  cp app/build/app/outputs/flutter-apk/app-release.apk "$APK"

  if [ "$DRY" = "1" ]; then
    echo "dry run: nothing pushed, apk at $APK"
    exit 0
  fi

  # signed tag, same key as the commits
  git tag -s "v$V" -m "MakaGO $V"
  git push origin "v$V"

  # the hand written notes, then the merged PRs since the last tag
  BODY=$(mktemp)
  cat "$NOTES" > "$BODY"
  LAST=$(git tag -l 'v*' --sort=-creatordate | sed -n 2p)
  { echo; gh api "repos/{owner}/{repo}/releases/generate-notes" \
      -f tag_name="v$V" ${LAST:+-f previous_tag_name="$LAST"} \
      --jq .body; } >> "$BODY"
  gh release create "v$V" "$APK" --title "MakaGO $V" --prerelease \
    --notes-file "$BODY"
  rm "$BODY"
  ;;

*)
  echo "usage: ./release.sh open <version> | publish <version> <notes.md> [--dry-run]"
  exit 1
  ;;
esac
