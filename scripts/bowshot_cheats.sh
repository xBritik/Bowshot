#!/bin/bash
# SPDX-License-Identifier: MIT
# Gives the player the cheats that ship with the game's profile (dm/games/<title ID>/cheats/<build>.txt), in the folder the game app reads. They are all off until
# the player turns them on in the Cheats menu. A file already there is the player's and is never touched.
# Usage: bowshot_cheats.sh <title ID> [<cheats folder>]      (default ~/Library/Application Support/nxnative/<title ID>/cheats)
set -euo pipefail
TITLE="${1:?Usage: bowshot_cheats.sh <title ID> [<cheats folder>]}"
SOURCE="$(cd "$(dirname "$0")/.." && pwd -P)/dm/games/$TITLE/cheats"
DIR="${2:-$HOME/Library/Application Support/nxnative/$TITLE/cheats}"
mkdir -p "$DIR"
for file in "$SOURCE"/*.txt; do
  [[ -f "$file" ]] || continue
  target="$DIR/$(basename "$file")"
  [[ -e "$target" ]] && continue
  cp "$file" "$target"
  echo "Cheats added: turn them on in the game's Cheats menu."
done
