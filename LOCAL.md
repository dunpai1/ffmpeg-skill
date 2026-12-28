# macOS / DSH install notes — this fork

Fork: <https://github.com/dunpai1/ffmpeg-skill> · upstream: <https://github.com/kajisho5/ffmpeg-skill>
· MIT. The fork has followed upstream 5.x since 2026-12-28 (v5.5.2). Upstream 5 is one Rust program
shipped from npm as `ffmpeg-skill`; the 4.x Python scripts, their tests and `run.sh` are gone.

What the fork adds on top of upstream:

| Path | What it is |
| --- | --- |
| `bin/sync-to-dsh.sh` | Installs this checkout's version into the DSH skills directory via upstream's installer |
| `bin/update-from-upstream.sh` | Follows upstream release tags: merge, verify, sync, push |
| `LOCAL.md` | This file: this machine's install and the update procedure |

## Installed on this machine

- Skill: `~/.dsh/skills/ffmpeg-skill/SKILL.md`
- Program: `~/Library/Application Support/ffmpeg-skill/bin/ffmpeg-skill`
- Link: `~/.local/bin/ffmpeg-skill` (that directory is on `PATH`)
- FFmpeg: `~/.local/bin/ffmpeg`, 9.0.2

Use the skill's own instructions: start with `ffmpeg-skill` (or `npx -y ffmpeg-skill@<version>`),
`ffmpeg-skill --help`, or `ffmpeg-skill NAME --help`. If the command is not found, the skill file
also names the absolute program path. The speech model is separate:
`ffmpeg-skill setup speech` (not installed by this fork's update).

`ffmpeg-skill doctor` reports `ready: ffmpeg-skill 5.5.2` and ffmpeg 9.0. Its line
`skill: no agent has it yet` only scans the Claude/Cursor/Codex skills folders upstream knows; it
does not look in `~/.dsh/skills`, so that line is expected on this DSH install.

## Updating

The fork is the update source: the installed skill and program both come from the release named in
this checkout, not from a hand-edited copy.

```sh
bin/update-from-upstream.sh           # newest vX.Y.Z: fetch, merge, verify, sync, push
bin/update-from-upstream.sh --check   # report only; exit 10 means a release is waiting
```

- Exit `0` = already current, `10` = updated (with `--check`: update available), `4` = the release
  clashes with this fork's edits and nothing was merged. It refuses a dirty tree, and a failed
  check or sync leaves the merge in place but neither syncs nor pushes.
- Conflicts are predicted with `git merge-tree` before anything is touched, so the working tree is
  never left half-merged.
- The version comes from `Cargo.toml` (`package.version`); the release tag is the newest `vX.Y.Z`
  from `git ls-remote --tags upstream`.
- The old Python contract tests are gone in 5.x and this machine has no Rust toolchain. The update
  script's verification therefore checks the merged `Cargo.toml` version and that
  `skills/ffmpeg-skill/SKILL.md` is the 5.x skill (frontmatter `name: ffmpeg-skill`, and the line
  "Run `ffmpeg-skill`"). It does not run upstream's cargo tests.
- `bin/sync-to-dsh.sh` reads the version, then runs upstream's installer:

  ```sh
  npx -y ffmpeg-skill@<version> setup --dir "${DSH_SKILLS_DIR:-$HOME/.dsh/skills}"
  ```

  That writes the skill text (replacing the whole `ffmpeg-skill` directory), installs the program in
  `~/Library/Application Support/ffmpeg-skill/bin/` and makes the `~/.local/bin/ffmpeg-skill` link.
  It needs network access. `npm_config_cache` defaults to
  `${FFMPEG_SKILL_STATE_DIR:-${XDG_STATE_HOME:-$HOME/.local/state}/ffmpeg-skill}/npm-cache`
  because `~/.npm` has root-owned files that fail with EPERM; set `npm_config_cache` to override.
- Everything goes to `${FFMPEG_SKILL_STATE_DIR:-${XDG_STATE_HOME:-$HOME/.local/state}/ffmpeg-skill}/update.log`.
  A DSH schedule runs the script every Monday with
  `FFMPEG_SKILL_STATE_DIR=/Volumes/YDCP/deepseek/tmp/state/ffmpeg-skill` and reports the log.
- Before the 5.5.2 migration the last good 4.x tip is the local branch
  `backup/pre-v5.5.2-20261228` (not pushed). Do not use it for new work.
