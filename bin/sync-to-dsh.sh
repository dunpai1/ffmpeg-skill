#!/bin/sh
# Install this checkout's ffmpeg-skill release into a DSH skills directory.
#
#   bin/sync-to-dsh.sh [TARGET]     default: ${DSH_SKILLS_DIR:-$HOME/.dsh/skills}/ffmpeg-skill
#
# ffmpeg-skill 5 is one Rust program installed from its npm release. Upstream's own installer
# (`ffmpeg-skill setup --dir`) writes the skill text into the skills directory, puts the
# program in the user's Application Support directory and links it into ~/.local/bin. Use it
# rather than copying files by hand; it also replaces the old 4.x install as a whole.
set -eu

repo=$(cd "$(dirname "$0")/.." && pwd)
target=${1:-${DSH_SKILLS_DIR:-$HOME/.dsh/skills}/ffmpeg-skill}

[ -f "$repo/skills/ffmpeg-skill/SKILL.md" ] && [ -f "$repo/Cargo.toml" ] || {
    echo "not a ffmpeg-skill checkout: $repo" >&2
    exit 1
}

case "$target" in
    /*) ;;
    *) target="$PWD/$target" ;;
esac
if [ "$(basename "$target")" != ffmpeg-skill ]; then
    echo "target must be a directory named ffmpeg-skill: $target" >&2
    exit 1
fi

version=$(sed -n 's/^version[[:space:]]*=[[:space:]]*"\([0-9][0-9.]*\)".*/\1/p' "$repo/Cargo.toml" | head -1)
[ -n "$version" ] || { echo "cannot read the package version from $repo/Cargo.toml" >&2; exit 1; }

# ~/.npm on this machine contains root-owned files (EPERM). Keep npm's cache beside the
# update state, which is writable to the user.
state=${FFMPEG_SKILL_STATE_DIR:-${XDG_STATE_HOME:-$HOME/.local/state}/ffmpeg-skill}
export npm_config_cache=${npm_config_cache:-$state/npm-cache}
mkdir -p "$npm_config_cache"

echo "installing ffmpeg-skill $version into $target"
(cd "$repo" && npx -y "ffmpeg-skill@$version" setup --dir "$(dirname "$target")") || {
    echo "upstream setup failed for ffmpeg-skill@$version" >&2
    exit 1
}

if ! grep -q '^name: ffmpeg-skill' "$target/SKILL.md" 2>/dev/null; then
    echo "setup finished but $target/SKILL.md is missing or not ffmpeg-skill" >&2
    exit 1
fi
echo "synced $version from $repo -> $target"
