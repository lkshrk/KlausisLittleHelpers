---
name: klh-release
description: Prepare a KLH release without tagging or pushing - group the commits since the last tag into one commit per topic, write each topic for its reader, squash with scripts/release-squash.py, update the docs and CHANGELOG.md, then hand scripts/release.sh to the user. Use for "prepare the release", "get ready to release", "cut a release", "squash for release", "squash the commits since the tag", "write the changelog", "release notes", or before running scripts/release.sh.
---

# KLH release preparation

The scripts check and rewrite; you group, write, ask and verify. Scripts: `scripts/release-squash.py`, `scripts/release-notes.py` (code in `scripts/klhrelease/`); details: `docs/4. Deep Dive/Tooling and Tests.md`, Preparing a release.

Everything you write (commit messages, plan text, docs): no AI attribution, no session links, ASCII only (no em dashes, no curly quotes; the squash refuses a non-ASCII topic and `scripts/check.sh` fails on one). Never tag, push or publish. Ask decisions one at a time; never ask the user to check anything in game.

## 1. Preconditions

- `git fetch origin` first; stop if it fails: the pushed check reads the local `origin/<branch>` ref, and a missing or stale one hides pushed commits.
- On the release branch (normally `main`), `git status` clean. No other agent may commit during the run: if HEAD moves, stop, ask the user to stop the other sessions, and start over here.
- `Libs/` must hold the fetched libraries (the squash copies them into its temporary clone and refuses without them): run `scripts/libs.sh` when they are missing.
- `scripts/check.sh` must pass on HEAD before anything is grouped; a failure here is reported to the user, not fixed by this skill.
- Find the base (the same rule as the script) and list the range with its files:

```sh
git tag --merged HEAD --sort=-version:refname | grep -xE '[0-9]+\.[0-9]+\.[0-9]+' | head -1
git log --oneline --stat <base>..HEAD
```

- Stop and say why if any of those commits is on `origin` (`git branch -r --contains <sha>`) or the range holds a merge commit.

## 2. Group the commits

- One topic per feature or bugfix as a player would name it. Tooling, tests, data-tool and agent-doc work go in non-player topics (`"player": false`), usually one or a few.
- A commit is never split. A mixed commit joins the topic it mostly serves; name it in the plan table.
- Topics are built in the order of their last commit, commits inside a topic in their original order. A topic that needs a later topic's code must be merged with it.
- Write the plan to a fresh folder (`mktemp -d`), never into the repository. `base` is the exact tag name, `head` the full 40-character `git rev-parse HEAD`; commit shas may be short.

```json
{
  "base": "0.6.0",
  "head": "<git rev-parse HEAD>",
  "branch": "<git branch --show-current>",
  "topics": [
    {"subject": "...", "body": "...", "player": true, "commits": ["<sha>", "..."]}
  ]
}
```

Subjects: one line, at most 72 characters. Every body non-empty. Every commit of the range in exactly one topic.

## 3. Write for the reader

Player topics end up in `CHANGELOG.md` as two lists, `## Features` and `## Bug fixes`, with no heading per topic. A bullet starting with "Fixed:" goes to Bug fixes without that word, every other bullet to Features. A player body is bullet lines only (the squash refuses prose).

- One bullet per change. Only a big feature (a new page, a group of new content) gets a second bullet, and only for what a player would miss otherwise.
- Small fixes and changes need not be in the changelog at all: make them non-player topics.
- The subject names the feature as the UI names it (the page, button or setting title).
- A bullet is one or two sentences saying what the player sees and does. A fix starts with "Fixed:".
- No file, function, test or setting-key names. A slash command or a setting's visible title is fine.

Two bullets that hit the tone:

```
- Without TradeSkillMaster the Crafting page still shows and explains what it needs.
- In every list you can drag the scroll bar or click above or below it.
```

Non-player topics are read by developers in `git log`: a short prose body saying what changed and why, file and script names welcome. The squash adds the `Release-Notes: skip` trailer itself; do not write it.

## 4. Approval

Show the plan as a table (subject, player or not, short shas, mixed commits noted), then the changelog as it will read (render it with `notes.render` from `scripts/klhrelease/notes.py`). Wait for the user's approval. On any change, update the plan file and show it again; nothing is rewritten before an explicit approval.

## 5. Squash

```sh
python3 -I scripts/release-squash.py <plan>
```

- Exit 0: every topic `ok`, then `tree: identical`. Exit 1: a failure or `tree: differs`. Exit 2: refused, one problem per line (base not the last tag, HEAD moved, dirty tree, a commit in no topic or in two, a pushed commit, missing `Libs/`, a subject or body rule); fix the plan or the cause and rerun.
- It builds in a temporary clone; the branch is untouched. Each topic commit runs the pre-commit hooks (the test hook, about 20 s, runs for each topic that stages Lua or TOC files) and is signed with the user's key: tell the user beforehand to expect one signing prompt per topic. Run it in the background and wait.
- A `FAILED <subject>: <error>` line stops the build: only the first failure shows, no `tree:` line follows, and the last line is `error: topic <subject> failed`. Merge that topic with the topic it depends on, or move a commit to another topic (a topic's position follows its last commit); for `tree: differs` the same. Show the changed plan (step 4) and rerun. Never weaken a hook or a test.
- An error saying the git config changed during the build (a hook or another session): stop, tell the user, never `--apply`.
- Only after exit 0:

```sh
python3 -I scripts/release-squash.py <plan> --apply
```

- It builds everything again: the hooks and one signing prompt per topic again; run it in the background.
- Exit 2: refused, nothing ran. For `backup branch ... already exists`, report it and ask the user what to do; never delete it unasked.
- Success prints `backup: backup/pre-release-<tag>-<old head>` and `commit <sha> <subject>` per new commit. Report the backup branch.
- `error: nothing moved: ...`: the branch is as before (for HEAD moved, go back to step 1).
- Any other non-zero exit: run `git branch --list 'backup/pre-release-*'` and `git log --oneline -5`, report both to the user, and wait.

Redo after a successful apply (a topic is wrong, the user wants it regrouped): with the user's agreement, `git reset --hard <backup>`, check `git rev-parse HEAD` equals `git rev-parse <backup>`, `git branch -D <backup>`, and restart at step 2.

## 6. Docs and changelog

- Update `README.md` (feature sections, optional addons, data sources) and the Deep Dive docs where a player topic changes what they describe. `docs/curseforge.md` follows by itself: the pre-commit hook regenerates and stages it with `README.md`. Confirm with `python3 -I scripts/curseforge.py --check`.
- After `--apply`, every topic commit but the last is final. The last may change only by amending, and only before the `Prepare release` commit exists: a doc edit belonging to it with `git add <files> && git commit --amend --no-edit`, a reworded message with `git commit --amend -F <file in the mktemp folder>`. Every other doc edit goes into the `Prepare release` commit. A wrong earlier topic means the redo path above.
- Decide the bump now: recommend `minor` when any player topic adds a feature, `patch` for fixes only, never `major` unless the user asks, and wait for the user's answer. X.Y.Z is the base tag with that bump applied.
- `python3 -I scripts/release-notes.py` writes `CHANGELOG.md` from the commit messages (`# What's new`, then `## Features` and `## Bug fixes`). Read it as a player would; never edit the file by hand.
- Commit `CHANGELOG.md` and the remaining doc edits, staged by path, with a message file holding exactly: subject `Prepare release X.Y.Z`, a blank line, one body sentence, a blank line, `Release-Notes: skip`. Then:

```sh
python3 -I scripts/release-notes.py --check
```

It exits 1 while `CHANGELOG.md` is stale and 2 on a git error. `scripts/test.sh` does not run it; you do.

## 7. Check and hand over

- `scripts/check.sh` must pass on the final tree, never `--no-verify`. A failure caused by the step-6 edits is fixed and amended into the `Prepare release` commit (`git commit --amend --no-edit`). Any other failure existed at the original HEAD: stop and report it.
- Tell the user, once:
  - run `scripts/release.sh <bump chosen in step 6>` (it tags and pushes);
  - once the release is published, paste `docs/curseforge.md` into the CurseForge project description (CurseForge has no API for it);
  - after that, the backup branch can go with `git branch -D <backup>`.

End with the new commits, the backup branch, and the check result.
