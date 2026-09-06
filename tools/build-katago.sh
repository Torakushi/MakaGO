#!/bin/sh
# Builds the KataGo engine for android arm64 into the app jniLibs dir.
# The .so is never committed: run this once before building the apk.
# Needs the android NDK and the eigen headers.
set -e

KATAGO_COMMIT=398712f6a8e3a15befefb922c13c152955752652

ROOT=$(cd "$(dirname "$0")/.." && pwd)
OUT_DIR="$ROOT/app/android/app/src/main/jniLibs/arm64-v8a"
OUT="$OUT_DIR/libkatago.so"
STAMP="$OUT_DIR/libkatago.commit"

if [ -f "$OUT" ] && [ -f "$STAMP" ] && [ "$(cat "$STAMP")" = "$KATAGO_COMMIT" ]; then
  echo "libkatago.so already built for $KATAGO_COMMIT"
  exit 0
fi

NDK=${ANDROID_NDK_HOME:-}
if [ -z "$NDK" ]; then
  for base in "${ANDROID_HOME:-/nonexistent}" "$HOME/Library/Android/sdk" /usr/local/lib/android/sdk; do
    if [ -d "$base/ndk" ]; then
      NDK="$base/ndk/$(ls "$base/ndk" | sort -V | tail -1)"
      break
    fi
  done
fi
[ -n "$NDK" ] && [ -d "$NDK" ] || { echo "no android NDK found, set ANDROID_NDK_HOME" >&2; exit 1; }

EIGEN=""
for dir in /opt/homebrew/share/eigen3/cmake /usr/local/share/eigen3/cmake \
           /usr/share/eigen3/cmake /usr/lib/cmake/eigen3; do
  if [ -d "$dir" ]; then EIGEN="$dir"; break; fi
done
[ -n "$EIGEN" ] || { echo "eigen headers not found (brew install eigen / apt install libeigen3-dev)" >&2; exit 1; }

WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT

git init -q "$WORK/katago"
git -C "$WORK/katago" fetch -q --depth 1 https://github.com/lightvector/KataGo.git "$KATAGO_COMMIT"
git -C "$WORK/katago" checkout -q FETCH_HEAD

# bionic does not define BYTE_ORDER, arm64 android is always little endian
cmake -S "$WORK/katago/cpp" -B "$WORK/build" \
  -DCMAKE_TOOLCHAIN_FILE="$NDK/build/cmake/android.toolchain.cmake" \
  -DANDROID_ABI=arm64-v8a -DANDROID_PLATFORM=android-34 \
  -DUSE_BACKEND=EIGEN -DCMAKE_BUILD_TYPE=Release \
  -DEigen3_DIR="$EIGEN" \
  -DCMAKE_CXX_FLAGS="-DBYTE_ORDER=1234 -DLITTLE_ENDIAN=1234 -DBIG_ENDIAN=4321"
cmake --build "$WORK/build" -j "$(getconf _NPROCESSORS_ONLN)"

"$NDK"/toolchains/llvm/prebuilt/*/bin/llvm-strip "$WORK/build/katago"

mkdir -p "$OUT_DIR"
cp "$WORK/build/katago" "$OUT"
echo "$KATAGO_COMMIT" > "$STAMP"
echo "built $OUT"
