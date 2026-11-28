#!/bin/sh
# Copy this checkout's skill payload into a DSH skills directory.
#
#   bin/sync-to-dsh.sh [TARGET]     default: ${DSH_SKILLS_DIR:-$HOME/.dsh/skills}/ffmpeg-skill
#
# The checkout is the source of truth: `run.sh`, `LOCAL.md` and the note at the top of `SKILL.md`
# live here, so an upstream merge is followed by this script instead of a hand-edited install.
# It overwrites in place and never deletes: if a release removes a file, remove the stale copy by
# hand (LOCAL.md, "Updating").
set -eu

src=$(cd "$(dirname "$0")/.." && pwd)
dst=${1:-${DSH_SKILLS_DIR:-$HOME/.dsh/skills}/ffmpeg-skill}

[ -f "$src/SKILL.md" ] || { echo "not a checkout: $src" >&2; exit 1; }
if [ -d "$dst" ] && [ -n "$(ls -A "$dst" 2>/dev/null)" ] && [ ! -f "$dst/SKILL.md" ]; then
    echo "refusing: $dst exists and is not a skill directory" >&2
    exit 1
fi

mkdir -p "$dst"
for f in SKILL.md README.md LICENSE run.sh LOCAL.md; do
    cp "$src/$f" "$dst/$f"
done
for d in scripts references templates mcp docs; do
    mkdir -p "$dst/$d"
    # tar, not cp -R: it can leave __pycache__ behind without deleting anything in the target.
    ( cd "$src/$d" && tar cf - --exclude '__pycache__' --exclude '*.pyc' . ) |
        ( cd "$dst/$d" && tar xf - )
done

chmod +x "$dst/run.sh"

version=$(sed -n 's/^[[:space:]]*"version": "\([0-9][0-9.]*\)".*/\1/p' "$src/package.json" | head -1)
echo "synced ${version:-unknown} from $src -> $dst"
