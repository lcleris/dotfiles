---
name: verify-bootstrap
description: Check that the dotfiles install cannot break a Mac. Use in ~/dotfiles before committing any change to bootstrap.sh, install/steps.sh, links.tsv, scripts/cliproxy-secrets.sh, .gitattributes, or to which folders under .config/ or .claude/ exist, and whenever someone asks whether the install is safe to run on an existing machine.
---

# Verify the bootstrap install

`test/verify-bootstrap.py` runs the real `bootstrap.sh link cliproxyapi` (steps from `install/steps.sh`, macOS hooks from `install/os/macos.sh`) in a throwaway HOME and a throwaway copy of the repo. It does this once for every combination of the starting states below, and checks seven properties on the result. Nothing touches the real HOME, Homebrew, or Keychain.

## The properties

Each one is a promise the install makes, and the harm if it breaks.

| | Property | Harm if broken |
|---|---|---|
| P1 | The steps exit 0 from every starting state. | `set -e` stops the install halfway, and later steps never run. |
| P2 | Every tracked file under `.config/` and `.claude/` resolves from its home path to the repo file. No other link points into the repo. `$(brew --prefix)/etc/cliproxyapi.conf` reaches the repo config, the brew service starts, and both git filters are set. | A tool silently runs on a stale or missing config, or a config gets linked to the wrong place. |
| P3 | Every file the user already had is still readable. It stays at its path, is adopted into the repo at that path, or survives in a `<name>.bak.<time>` copy of itself or of a folder holding it. | User data is gone. |
| P4 | The install changes the repo only by adopting a conflicting user file (`stow --adopt`). | Generated or machine-local files end up in a public git repo. |
| P5 | `~/.claude` is a real directory, and `~/.cli-proxy-api` is a real directory with mode 700. | Logs or OAuth tokens get written into the repo, or tokens become readable by other users. |
| P6 | A second run exits 0 and leaves exactly the same state. | Every rerun drifts the machine further. |
| P7 | Both orders of the two steps end in the same state, from a clean HOME and from a used one. | `bootstrap.sh <steps>` gives a different machine depending on argument order. |

## Bounds and assumptions

The starting states are every combination of these slots, 40 in all (`SLOTS` in the script):

| Slot | States |
|---|---|
| `~/.config/fish` (stands in for every folder stowed into `~/.config`) | absent, symlink to elsewhere, real dir with a user file, real dir with a user `config.fish` that conflicts with the repo's, plain file |
| `~/.claude/commands` | absent, real dir with a user command |
| `~/.claude/settings.json` | absent, the file Claude Code writes on first launch |
| `~/.cli-proxy-api` | absent, mode-755 dir holding an OAuth token |

Assumptions:
- `brew` is a fake that answers `--prefix` and logs every other call.
- `USER` is set to a name with no Keychain entry, so the cliproxy smudge filter keeps its placeholders. That keeps real secrets out of `/tmp`, and it also means the Keychain branch of `scripts/cliproxy-secrets.sh` is not exercised.
- `stow`, `git` and `jq` are the real versions on PATH.

Not covered:
- The steps `preflight`, `secrets`, `homebrew`, `clone`, `packages`, `shells` and `tools`. They talk to the network, sudo, the Keychain or Homebrew.
- Whether `packages/Brewfile` installs cleanly.
- Linux and Windows. The harness runs the macOS path only; `links.tsv`'s `windows` rows are not checked.
- Folders under `~/.config` other than `fish`, beyond the assumption that stow treats them the same way.
- States outside the table, such as unreadable files or a full disk.

## Run it

```bash
cd ~/dotfiles
cpuq python3 test/verify-bootstrap.py   # or: mise run verify. Drop cpuq if it is not on PATH.
```

It needs macOS (it copies with `cp -c`), python3, stow, git and jq. It takes about 10 s on 10 cores, and `-j N` sets the number of parallel cases. The exit code is 0 only when nothing fails.

Each `FAIL` line names one violation, how many starting states hit it, and one of them as `slot=state+…`. The last line counts what ran.

## Known findings

None at the sync commit: the check passes. Commit 25585d9 fixed the three it first reported, which the Ansible playbook already had: a real `~/.claude/commands` was deleted with `rm -rf`, an old folded `~/.config/herdr` link stayed folded, and a plain file where a stowed folder belongs made stow abort. The repo no longer ships `commands` or herdr; the last two rows of the break table bring the plain-file one back.

When the check reports a finding you do not fix, list it here with its steps, so the next agent can tell it from a new break.

## A real bug or a modeling error?

A new `FAIL` is a real bug when the step really did that on disk. Rerun the one case by hand to see it:

```bash
r=$(mktemp -d); mkdir -p "$r/home" "$r/bin" "$r/prefix/etc"
git clone -q ~/dotfiles "$r/dotfiles"; cp ~/dotfiles/bootstrap.sh ~/dotfiles/links.tsv "$r/dotfiles/"; cp -R ~/dotfiles/install "$r/dotfiles/"
printf '#!/bin/sh\n[ "$1" = --prefix ] && echo %s/prefix || echo "brew $*"\n' "$r" > "$r/bin/brew"; chmod +x "$r/bin/brew"
# seed the case's slot states under $r/home, then:
HOME="$r/home" USER=verify-bootstrap-nobody DOTFILES_DIR="$r/dotfiles" PATH="$r/bin:$PATH" \
  bash "$r/dotfiles/bootstrap.sh" link cliproxyapi
```

It is a modeling error when the script and the harness disagree about what the install should do. That happens in four places:

- **`links.tsv`** is the contract. `step_link` builds every stow call and `--ignore` from its `unix` rows, and the harness's `home_target()` reads the same rows. Because both read one table, the harness also holds hand-written `ANCHORS` (a few repo paths and where they must land) and two pinned P5 promises; a wrong row fails there instead of agreeing with itself. Add an anchor when a new row encodes a promise worth keeping.
- **P5's list** is every `links.tsv` target plus the two pinned promises (`~/.claude` real, `~/.cli-proxy-api` real with mode 700).
- **`STEPS`** lists the steps that run. If a new step writes into HOME without the network or sudo, add it, and add a slot for what it meets.
- **Snapshot normalization** replaces the case path with `CASE` and backup timestamps with `TIME`. A P6 or P7 diff that shows only a value like that is a harness bug.

Never weaken a property or drop a slot just to get a pass. If the code is right and a property is wrong for a reason the user agrees with, change the property, update the table above, and say why in the commit.

## When you change the verification

Reprove that it can still fail. Break the code in each of these ways, one at a time, and run the check. Each one must add the listed violation on top of the known findings, if any. Then restore the file with `git checkout -- install/steps.sh links.tsv`.

| Break | Must add |
|---|---|
| delete the `unix .claude/skills -` row in `links.tsv` | P2 `links.tsv sends .claude/skills/… to …, want None` |
| change `700` to `755` on the `.config/cli-proxy-api` row | P5 mode |
| remove `--adopt` from `restow()` in `install/steps.sh` | P1 |
| remove the `chmod "$mode" "$target"` line in `step_link` | P5 mode |
| replace `move_aside "$dest"` in `step_link`'s `find` loop with `rm -f "$dest"` | P3 `~/.config/fish` lost |
| drop the `grep -qxF .DS_Store … \|\|` guard | P6 |
| add `touch "$DOTFILES_DIR/.config/fish/generated.fish"` at the top of `step_link` | P4 |

## Coverage and sync

The verification describes these files and functions:

- `bootstrap.sh` (finding the code, OS dispatch) and `install/steps.sh`, in `step_link`, `link_rows`, `step_cliproxyapi`, `restow`, `move_aside` and `main`'s step and contract checks
- `links.tsv`, the `unix` rows
- `install/os/macos.sh`, only that it satisfies the contract (its hooks do not run)
- `scripts/cliproxy-secrets.sh`, the smudge path with no secret stored (it reads through `.local/bin/secret`)
- `.gitattributes`, the filter assignments
- the folder layout of `.config/` and `.claude/`

**Sync commit:** `2de14cc73ae26323d549d97c0460cbb6fdda6cbf`

To see whether the verification needs another look:

```bash
git diff --stat 2de14cc7..HEAD -- bootstrap.sh install links.tsv scripts/cliproxy-secrets.sh .gitattributes
git diff --stat 2de14cc7..HEAD --diff-filter=AD -- .config .claude
```

If that commit is no longer in the history (after a squash merge), diff from the commit that last changed this file instead: `git log -1 --format=%H -- .claude/skills/verify-bootstrap/SKILL.md`.

Move the sync commit forward only after you have read the covered changes, updated the harness where they change the contract, run the check, and seen it pass or show exactly the known findings. Run the break table too if you changed the harness.
