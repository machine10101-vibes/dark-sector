#!/usr/bin/env bash
# Run against the actual directory that will be published, including pack-only updates.
set -euo pipefail
tools_dir="$(cd "$(dirname "$0")" && pwd)"
cd "${1:-web}"
if grep -Fq "pack-loader.js" index.html; then
    test -f pack-loader.js
    python3 "$tools_dir/web_update.py" --check .
fi

read -r magic format major minor patch < <(od -An -tu4 -N20 -w20 index.pck)
if [[ "$magic" != 1129333831 ]]; then
    echo "Invalid Godot pack header in index.pck" >&2
    exit 1
fi
version="$major.$minor.$patch"
if ! grep -aFq "Godot Engine v$version." index.wasm; then
    echo "index.pck was built with Godot $version. Rebuild it with the editor matching index.wasm." >&2
    exit 1
fi
for asset in index.pck index.wasm; do
    bytes=$(wc -c < "$asset" | tr -d ' ')
    if ! grep -Eq "\"$asset\"[[:space:]]*:[[:space:]]*$bytes[,}]" index.html; then
        echo "Expected $asset size $bytes in index.html. Refresh the export metadata." >&2
        exit 1
    fi
done
echo "Web pack and runtime match Godot $version. Both download sizes verified."
