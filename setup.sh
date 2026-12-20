#!/bin/bash
# Run once on your Mac before `xcodegen`: fetches zsign (MIT) into the project.
set -e
cd "$(dirname "$0")"
DEST=Elyra/ZSign/zsign
if [ ! -d "$DEST" ]; then git clone --depth 1 https://github.com/zhlynn/zsign.git "$DEST"; fi
rm -rf "$DEST/.git"
SRC="$DEST/src"; [ -d "$SRC" ] || SRC="$DEST"
echo "zsign sources: $SRC"
if grep -rq "class ZBundle" "$SRC" && grep -rq "class ZSignAsset" "$SRC"; then
  echo "OK: ZBundle/ZSignAsset API found, bridge should compile."
else
  echo "WARNING: this zsign version has no ZBundle/ZSignAsset."
  echo "Adjust Elyra/ZSign/ZsignBridge.mm to its signing entry point (see its main.cpp)."
fi
echo "Next: xcodegen && open Elyra.xcodeproj"
