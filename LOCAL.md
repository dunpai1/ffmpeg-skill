# macOS / DSH install notes — this fork

Fork: <https://github.com/dunpai1/ffmpeg-skill> · upstream: <https://github.com/kajisho5/ffmpeg-skill>
· MIT. Forked at `4.25.0` (2026-11-28), after `ffmpeg-skill@4.24.0` had been installed from npm
into `~/.dsh/skills/ffmpeg-skill`, the DeepSeek Harness skills directory.

What the fork adds on top of upstream `main`:

| Path | What it is |
| --- | --- |
| `run.sh` | Launcher that pins `/opt/homebrew/bin/python3.14`, for contexts where `python3` is Apple's 3.9.6 |
| `LOCAL.md` | This file: the machine's Python/FFmpeg situation and the update procedure |
| `bin/sync-to-dsh.sh` | Copies the skill payload from this checkout into `${DSH_SKILLS_DIR:-~/.dsh/skills}/ffmpeg-skill` |
| the note at the top of `SKILL.md` | Tells the reading agent to fall back to `run.sh` when `python3` is 3.9.6 |

`skills/ffmpeg-skill/SKILL.md` is generated from the root `SKILL.md`
(`python3 .github/scripts/build_plugin_skill.py --write`) and a test keeps the two identical, so the
note is written in the root file only.

## How to call a tool

```sh
S=~/.dsh/skills/ffmpeg-skill
python3 $S/scripts/probe.py clip.mp4 --json-brief      # python3 = 3.14.2 here
python3 $S/scripts/cut.py clip.mp4 --start 1:20 --end 2:05 -o cut.mp4
python3 $S/scripts/check.py out.mp4 --platform reels
python3 $S/scripts/_contract.py doctor
# fallback if python3 resolves to Apple 3.9.6 (minimal PATH):
$S/run.sh probe.py clip.mp4 --json-brief
```

`run.sh <tool>.py [args]` → `/opt/homebrew/bin/python3.14 <skill-dir>/scripts/<tool>.py [args]`.

## The Python situation (as of 2026-11-28)

- `/usr/bin/python3` is **3.9.6**, shipped inside Xcode Command Line Tools. It is not upgradeable in
  place: it is SIP-protected, root-owned, and reinstalling the CLT gives the same version back. Do
  not try to overwrite it — Apple's own tooling links against it.
- Instead, `~/.local/bin/python3`, `~/.local/bin/python`, `~/.local/bin/pip3` are symlinks to
  `/opt/homebrew/bin/python3` (**3.14.2**, `python@3.14`), and `~/.local/bin` is forced to the front
  of `PATH` in `~/.zprofile` and `~/.zshrc`. That second part matters: `/etc/zprofile` runs
  `path_helper` first, which puts `/usr/bin` ahead of anything appended later, so a plain "prepend
  if missing" left `python3` resolving to 3.9.6 in real login shells even though non-interactive
  tool shells saw 3.14.
- Verified: `zsh -lic 'python3 -V'` → `Python 3.14.2`; `pip3 -V` → pip 25.3 on 3.14.
- `run.sh` is kept as a fallback for contexts with a minimal `PATH` (GUI-launched apps), where
  `python3` can still be 3.9.6.
- Homebrew Python caveats: no `_tkinter` (`brew install python-tk@3.14` if a GUI needs it), and pip
  is PEP 668 externally-managed — `pip3 install X` fails by design; use a venv or
  `uv pip install --python /opt/homebrew/bin/python3 X`.

## Machine-specific caveats (measured, not guessed)

- `ffmpeg` 9.0.2 lives at `~/.local/bin/ffmpeg`; `doctor` reports FFmpeg 9.0.2 and 3 VideoToolbox
  encoders.
- **No fontconfig.** `doctor` reports every CJK/Indic script font as `unknown`, and `caption.py`
  warns "could not verify that this machine can render Chinese text". Chinese *did* render correctly
  in a burn test (libass fell back to a system CJK face), but for deliverables pass
  `--font-file "/System/Library/Fonts/PingFang.ttc"` (or another face) rather than relying on the
  fallback. `--lang zh` alone does not silence the warning.
- `--aspect 9:16 --fit crop` does not upscale: a 1920x1080 source yields 608x1080. That is intended;
  `export.py --preset reels` does the scale to 1080x1920.
- Apple VideoToolbox is opt-in (`--hw` / `FFMPEG_SKILL_HW=1`).
- `doctor` prints ``ffmpeg-skill unknown (this installed copy; re-run `npx ffmpeg-skill`)``
  because a copied install carries no `package.json`; that hint is upstream's and is no longer
  how this fork updates — see "Updating".
- MCP server (`mcp/server.py`) is present but **not** registered in DSH: its default `tools/list` is
  ~77 kB (~19k tokens), which is worse than loading this skill on demand.

## Updating

The fork is the update source: the skill is copied from a checkout, not installed from npm.

```sh
cd <this checkout>
git remote add upstream https://github.com/kajisho5/ffmpeg-skill.git   # once
git fetch upstream && git merge upstream/main                          # take a new release
bin/sync-to-dsh.sh                                                     # into ~/.dsh/skills
```

- A merge that rewrites the top of `SKILL.md` conflicts loudly: keep the fork's note, then
  `python3 .github/scripts/build_plugin_skill.py --write` (the generated `skills/ffmpeg-skill/SKILL.md`
  must match, `tests/test_contract.py` fails otherwise) and commit the merge.
- Pin the release rather than tracking `main` day by day while a deliverable is in flight: upstream
  ships breaking (`feat!`) changes between minor versions.
- `npm` is no longer the install path here. If you ever `npm pack` again,
  `export npm_config_cache=/tmp/npm-cache-ff` first — `~/.npm` has root-owned files that fail the
  install.
