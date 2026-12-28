#!/bin/sh
# Follow upstream releases: fetch, merge the newest release tag, verify, sync into the DSH
# skills directory, push.
#
#   bin/update-from-upstream.sh             # update if upstream has a newer release
#   bin/update-from-upstream.sh --check     # report only (exit 10 if an update exists)
#   bin/update-from-upstream.sh --no-push   # everything except `git push origin main`
#   bin/update-from-upstream.sh --no-sync   # leave the DSH install alone
#
# Exit codes: 0 up to date, 10 updated (or, with --check, update available), 2 bad argument,
#   3 dirty working tree, 4 merge conflict (nothing merged, tree untouched), 5 upstream unreachable
#   or no such ref, 6 verification failed (merge kept, nothing synced or pushed), 7 push failed.
#
# Overrides: FFMPEG_SKILL_UPDATE_REF (merge this ref instead of the newest tag, for rehearsals),
#   FFMPEG_SKILL_STATE_DIR (log and captured output), DSH_SKILLS_DIR (passed to the sync script).
set -eu

repo=$(cd "$(dirname "$0")/.." && pwd)
cd "$repo"

python=/opt/homebrew/bin/python3.14
[ -x "$python" ] || python=$(command -v python3)
PATH="$HOME/.local/bin:$PATH"
export PATH

check=0
do_push=1
do_sync=1
for arg in "$@"; do
    case "$arg" in
        --check) check=1 ;;
        --no-push) do_push=0 ;;
        --no-sync) do_sync=0 ;;
        -h|--help) awk 'NR > 1 && $0 != "set -eu" { print }' "$0"; exit 0 ;;
        *) echo "update-from-upstream: unknown argument: $arg" >&2; exit 2 ;;
    esac
done

state=${FFMPEG_SKILL_STATE_DIR:-${XDG_STATE_HOME:-$HOME/.local/state}/ffmpeg-skill}
mkdir -p "$state"
log=$state/update.log

say() {
    printf '%s\n' "$*"
    printf '%s %s\n' "$(date '+%Y-%m-%dT%H:%M:%S%z')" "$*" >> "$log"
}
die() {
    say "error: $*"
    exit "${2:-1}"
}

git rev-parse --is-inside-work-tree >/dev/null 2>&1 || die "$repo is not a git checkout"
branch=$(git rev-parse --abbrev-ref HEAD)
[ "$branch" = main ] || die "on branch '$branch'; switch to main before updating"
if [ -n "$(git status --porcelain)" ]; then
    git status --short >&2
    die "working tree is not clean; commit or stash first" 3
fi

current=$($python - <<'PY'
import tomllib
with open("Cargo.toml", "rb") as fh:
    print(tomllib.load(fh)["package"]["version"])
PY
)

say "checking upstream (local $current)"
if ! git ls-remote --tags --refs upstream > "$state/ls-remote.tags" 2>"$state/ls-remote.err"; then
    tail -3 "$state/ls-remote.err" >&2
    die "cannot read upstream tags (offline?)" 5
fi

latest=$($python - "$state/ls-remote.tags" <<'PY'
import re, sys

pattern = re.compile(r"^v(\d+)\.(\d+)\.(\d+)$")
best = None
for line in open(sys.argv[1]):
    ref = line.strip().rsplit("refs/tags/", 1)[-1]
    match = pattern.match(ref)
    if match:
        key = tuple(int(part) for part in match.groups())
        if best is None or key > best[0]:
            best = (key, ".".join(match.groups()))
print(best[1] if best else "")
PY
)
[ -n "$latest" ] || die "upstream has no vX.Y.Z release tag" 5

ref=${FFMPEG_SKILL_UPDATE_REF:-v$latest}
if [ -n "${FFMPEG_SKILL_UPDATE_REF:-}" ]; then
    say "using forced ref $ref"
elif $python - "$current" "$latest" <<'PY'
import sys

def key(version):
    return tuple(int(part) for part in version.split("."))

sys.exit(0 if key(sys.argv[2]) > key(sys.argv[1]) else 1)
PY
then
    :
else
    say "up to date: $current is the newest release ($ref)"
    exit 0
fi

if [ "$check" = 1 ]; then
    say "update available: $current -> $ref"
    exit 10
fi

say "fetching $ref"
git fetch --quiet --tags --depth 200 upstream || die "git fetch upstream failed" 5
git rev-parse --verify --quiet "$ref^{commit}" >/dev/null || die "upstream has no $ref" 5

if git merge-base --is-ancestor "$ref" HEAD; then
    say "already merged: $ref"
    exit 0
fi

say "merging $ref"
# Predict first: merging is all-or-nothing only when the result is clean, so a conflict is
# reported before the working tree is touched (an interrupted merge is what the user would see).
merge_rc=0
git merge-tree --write-tree --name-only HEAD "$ref" > "$state/merge-tree.out" 2>&1 || merge_rc=$?
if [ "$merge_rc" = 1 ]; then
    sed -n '2,30p' "$state/merge-tree.out" | sed 's/^/  /'
    die "conflict: $ref clashes on the files above; nothing merged" 4
fi
[ "$merge_rc" = 0 ] || tail -3 "$state/merge-tree.out" >&2

if ! git merge --no-edit --no-ff "$ref" > "$state/merge.out" 2>&1; then
    tail -20 "$state/merge.out" >&2
    die "merge of $ref did not complete; the merge is left in progress, resolve by hand" 4
fi
sed 's/^/  /' "$state/merge.out"

say "verifying the merged checkout"
if ! $python - "$latest" > "$state/verify.out" 2>&1 <<'PY'
import pathlib
import re
import sys
import tomllib

version = tomllib.loads(pathlib.Path("Cargo.toml").read_text())["package"]["version"]
if version != sys.argv[1]:
    raise SystemExit(f"Cargo.toml is {version}, expected {sys.argv[1]}")

skill = pathlib.Path("skills/ffmpeg-skill/SKILL.md").read_text()
front = re.match(r"---\n(.*?)\n---\n", skill, re.S)
if not front or not re.search(r"^name: ffmpeg-skill$", front.group(1), re.M):
    raise SystemExit("SKILL.md has no ffmpeg-skill frontmatter")
if "Run `ffmpeg-skill`" not in skill:
    raise SystemExit("SKILL.md does not describe the 5.x program")
print(f"verified ffmpeg-skill {version}: Cargo.toml, skills/ffmpeg-skill/SKILL.md")
PY
then
    tail -20 "$state/verify.out" >&2
    die "verification failed after merging $ref; merge kept, nothing synced or pushed" 6
fi
say "$(tail -1 "$state/verify.out")"

if [ "$do_sync" = 1 ]; then
    say "syncing the DSH install"
    if ! bin/sync-to-dsh.sh > "$state/sync.out" 2>&1; then
        tail -10 "$state/sync.out" >&2
        die "sync-to-dsh.sh failed; merge kept, nothing pushed" 6
    fi
    say "$(tail -1 "$state/sync.out")"
fi

if [ "$do_push" = 1 ]; then
    say "pushing origin/main"
    git push --quiet origin main || die "push failed; the merge stays local" 7
    say "pushed origin/main"
fi

say "updated: $current -> $latest"
exit 10
