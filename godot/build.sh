#!/usr/bin/env bash
set -euo pipefail

project_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
mode="${1:-release}"

if [[ $# -gt 1 || ! "$mode" =~ ^(release|debug)$ ]]; then
    printf 'Usage: %s [release|debug]\n' "$0" >&2
    exit 2
fi

if [[ -n "${GODOT_BIN:-}" ]]; then
    if ! command -v "$GODOT_BIN" >/dev/null 2>&1; then
        printf 'Godot executable not found: %s\n' "$GODOT_BIN" >&2
        exit 1
    fi
    godot_command=("$GODOT_BIN")
elif command -v godot4 >/dev/null 2>&1; then
    godot_command=(godot4)
elif command -v godot >/dev/null 2>&1; then
    godot_command=(godot)
elif command -v flatpak >/dev/null 2>&1 && flatpak info org.godotengine.Godot >/dev/null 2>&1; then
    godot_command=(flatpak run org.godotengine.Godot)
else
    printf 'Install Godot 4 and its matching Web export templates, or set GODOT_BIN.\n' >&2
    exit 1
fi

mkdir -p "$project_dir/exports/web"
# Keep previous exports out of Godot's asset scanner and subsequent game packs.
touch "$project_dir/exports/.gdignore"

"${godot_command[@]}" --headless --path "$project_dir" \
    "--export-$mode" Web "$project_dir/exports/web/index.html"

for file in index.html index.js index.wasm index.pck; do
    if [[ ! -s "$project_dir/exports/web/$file" ]]; then
        printf 'Export failed: missing or empty %s\n' "$file" >&2
        exit 1
    fi
done

printf '\nWeb %s build ready: %s/exports/web/index.html\n' "$mode" "$project_dir"
