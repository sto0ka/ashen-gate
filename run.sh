#!/usr/bin/env bash
set -euo pipefail
game_dir="$(cd "$(dirname "$0")" && pwd)"
engine="$game_dir/.tools/Godot_v4.7.2-stable_linux.x86_64"
if command -v godot >/dev/null 2>&1 && [[ "$(godot --version 2>/dev/null)" == 4.7.2* ]]; then
  engine="$(command -v godot)"
elif [[ ! -x "$engine" ]]; then
  mkdir -p "$game_dir/.tools"
  archive="$game_dir/.tools/godot.zip"
  curl -L --fail --show-error --silent \
    https://github.com/godotengine/godot/releases/download/4.7.2-stable/Godot_v4.7.2-stable_linux.x86_64.zip \
    -o "$archive"
  unzip -o -q "$archive" -d "$game_dir/.tools"
  chmod +x "$engine"
fi
# Import again when an update brought fonts, pictures or sounds this folder has not seen.
missing_import() {
  local file
  while IFS= read -r file; do
    [[ -e "$file.import" ]] || return 0
  done < <(find "$game_dir" \( -name '.*' -o -name docs -o -name dist -o -name out \) ! -path "$game_dir" -prune -o \
    -type d -exec test -e '{}/.gdignore' ';' -prune -o -type f \
    \( -name '*.ttf' -o -name '*.otf' -o -name '*.png' -o -name '*.jpg' -o -name '*.svg' -o -name '*.ogg' -o -name '*.wav' -o -name '*.mp3' -o -name '*.glb' \) -print)
  return 1
}
if [[ ! -d "$game_dir/.godot/imported" ]] || missing_import; then
  "$engine" --headless --editor --import --path "$game_dir" --quit >/dev/null
fi
exec "$engine" --path "$game_dir" "$@"
