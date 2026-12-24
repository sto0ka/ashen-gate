#!/usr/bin/env bash
# Builds the Windows and Linux downloads for itch.io into dist/itch.
set -euo pipefail
game_dir="$(cd "$(dirname "$0")" && pwd)"
godot="$game_dir/.tools/Godot_v4.7.2-stable_linux.x86_64"
templates="$game_dir/.tools/templates"
if [[ ! -x "$godot" ]]; then
  echo "Run ./run.sh once to download the Linux runtime." >&2
  exit 1
fi
if [[ ! -f "$templates/linux_release.x86_64" || ! -f "$templates/windows_release_x86_64.exe" ]]; then
  echo "Downloading the export templates (about 1 GB, once)"
  mkdir -p "$templates"
  curl -L --fail --show-error --silent -o "$templates/templates.zip" \
    https://github.com/godotengine/godot/releases/download/4.7.2-stable/Godot_v4.7.2-stable_export_templates.tpz
  unzip -o -q -j "$templates/templates.zip" templates/linux_release.x86_64 templates/windows_release_x86_64.exe -d "$templates"
  rm -- "$templates/templates.zip"
fi
version="$(date +%Y.%m.%d)-$(git -C "$game_dir" rev-parse --short HEAD)"
if [[ -n "$(git -C "$game_dir" status --porcelain --untracked-files=no)" ]]; then
  version="$version-modified"
fi

work="$(mktemp -d)"
trap 'rm -rf -- "${work:?}"' EXIT
export XDG_DATA_HOME="$work/data" XDG_CONFIG_HOME="$work/config" XDG_CACHE_HOME="$work/cache"
src="$work/src"
mkdir -p "$src"
cp -r "$game_dir"/{art,audio,assets,data,fonts,licenses,scripts,shaders,packaging,project.godot,main.tscn} "$src/"
find "$src" -name '*.import' -delete
sed "s|@TEMPLATES@|$templates|" "$game_dir/packaging/export_presets.cfg" > "$src/export_presets.cfg"
echo "Importing"
"$godot" --headless --editor --import --path "$src" --quit > "$work/import.log" 2>&1
"$godot" --headless --path "$src" --script res://packaging/notices.gd -- "$work/Godot.txt" > "$work/notices.log" 2>&1

out="$game_dir/dist/itch"
mkdir -p "$out"
build() { # <preset> <program>
  local dir="$work/ashen-gate-$1"
  mkdir -p "$dir/licenses"
  echo "Exporting $1"
  "$godot" --headless --path "$src" --export-release "$1" "$dir/$2" > "$work/$1.log" 2>&1 || true
  if [[ ! -s "$dir/$2" ]] || grep -q '^ERROR' "$work/$1.log"; then
    grep '^ERROR' "$work/$1.log" >&2 || true
    echo "The $1 export failed" >&2
    exit 1
  fi
  sed "s|@VERSION@|$version|" "$game_dir/packaging/README.txt" > "$dir/README.txt"
  cp "$work/Godot.txt" "$game_dir/licenses/Bonaval.md" "$game_dir/fonts/OFL-Cinzel.txt" "$dir/licenses/"
  cp "$game_dir/LICENSE" "$dir/LICENSE.txt"
  (cd "$work" && python3 -m zipfile -c "$out/ashen-gate-$1.zip" "ashen-gate-$1/")
}
build linux ashen-gate.x86_64
build windows AshenGate.exe
echo "$version" > "$out/version.txt"
rm -rf -- "${out:?}/page"
cp -r "$game_dir/packaging/page" "$out/page"
ls -lh "$out"
