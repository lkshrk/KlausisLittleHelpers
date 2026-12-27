---
name: klh-release
description: Cut a KLH release end to end after one approval - group the commits since the last tag into one commit per topic, write each topic for its reader, propose the version bump, then on the user's single approval squash with scripts/release-squash.py, update the docs and CHANGELOG.md, tag and push with scripts/release.sh, wait for CI and the published release, and clean up. Use for "prepare the release", "cut a release", "release it", "squash for release", "squash the commits since the tag", "write the changelog", "release notes", or instead of running scripts/release.sh by hand.
---

# KLH release

The scripts check and rewrite; you group, write, ask and verify. Scripts: `scripts/release-squash.py`, `scripts/release-notes.py` (code in `scripts/klhrelease/`); details: `docs/4. Deep Dive/Tooling and Tests.md`, Preparing a release.

Everything you write (commit messages, plan text, docs): no AI attribution, no session links, ASCII only (no em dashes, no curly quotes; the squash refuses a non-ASCII topic and `scripts/check.sh` fails on one). The user approves once, in step 4: the plan, the changelog and the version. Everything after runs without asking again, up to the published release; it stops and reports only on a failure named below. Never push or tag before that approval. Never ask the user to check anything in game.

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
- A bullet is one or two sentences saying what the player sees and does. A fix starts with "Fixed:" and a capital letter after it ("Fixed: After a /reload ..."): the word is dropped in the Bug fixes list.
- No file, function, test or setting-key names. A slash command or a setting's visible title is fine.

Two bullets that hit the tone:

```
- Without TradeSkillMaster the Crafting page still shows and explains what it needs.
- In every list you can drag the scroll bar or click above or below it.
```

Non-player topics are read by developers in `git log`: a short prose body saying what changed and why, file and script names welcome. The squash adds the `Release-Notes: skip` trailer itself; do not write it.

## 4. The one approval

Show, in one message:

- the plan as a table (subject, player or not, short shas, mixed commits noted);
- the changelog as it will read (render it with `notes.render` from `scripts/klhrelease/notes.py`);
- the version: `minor` when any player topic adds a feature, `patch` for fixes only, never `major` unless the user asks; name the resulting X.Y.Z (the base tag with that bump);
- what happens on approval: the check squash, the real squash with its backup branch, docs, screenshots and changelog, `scripts/check.sh`, push `main`, wait for CI, tag X.Y.Z and push the tag, wait for the release, delete the backup branch; and that each squash run asks for one signature per topic (two runs).

End with one question asking to approve the plan and release X.Y.Z. On any change the user asks for (a regrouping, a wording, the other bump), update the plan file and show it all again. That approval covers steps 5 to 8; do not ask again unless something below stops the run.

## 5. Squash

Run both in the background and wait; each topic commit runs the pre-commit hooks and is signed with the user's key.

```sh
python3 -I scripts/release-squash.py <plan>
```

- Exit 0: every topic `ok`, then `tree: identical`; go straight on to `--apply`.
- Exit 2: refused, one problem per line (base not the last tag, HEAD moved, dirty tree, a commit in no topic or in two, a pushed commit, missing `Libs/`, a subject or body rule). Fix the plan or the cause and rerun; a fix that changes a topic's grouping or text needs the plan shown again (step 4).
- Exit 1 with `FAILED <subject>: <error>` (only the first failure shows, the last line is `error: topic <subject> failed`) or `tree: differs`: merge that topic with the topic it depends on, or move a commit to another topic (a topic's position follows its last commit), show the changed plan (step 4) and rerun. Never weaken a hook or a test.
- An error saying the git config changed during the build (a hook or another session): stop, tell the user, never `--apply`.

```sh
python3 -I scripts/release-squash.py <plan> --apply
```

- Success prints `backup: backup/pre-release-<tag>-<old head>` and `commit <sha> <subject>` per new commit.
- Exit 2: refused, nothing ran. For `backup branch ... already exists`: stop and ask the user; never delete it unasked.
- `error: nothing moved: ...`: the branch is as before (for HEAD moved, go back to step 1).
- Any other non-zero exit: run `git branch --list 'backup/pre-release-*'` and `git log --oneline -5`, report both to the user, and stop.

## 6. Docs and changelog

- Update `README.md` (feature sections, optional addons, data sources) and the Deep Dive docs where a player topic changes what they describe and the topic commits do not already. `docs/curseforge.md` follows by itself: the pre-commit hook regenerates and stages it with `README.md`. Confirm with `python3 -I scripts/curseforge.py --check`.
- `scripts/ui-sim.sh store forever --save` redraws the store screenshots in `docs/screenshots/` (about 40 s; run `scripts/ui-sim.sh setup forever` first when it asks). It checks every picture and does not save one with a finding (exit 1). Then open every `saved:` picture at full size, not only a contact sheet, next to its version in the last tag, and look for what the check cannot see: cut-off or overlapping text, missing icons, an empty panel, a selected button or row that does not stand out, the EllesmereUI look missing, values that make no sense. Any finding of either kind stops the release and is reported. When the note window changed since the last tag, redraw `bossnotes-window` too with `KLH_UI_SIM_PROGRAM` set (`docs/4. Deep Dive/Tooling and Tests.md`, `store`). Changed pictures go into the `Prepare release` commit.
- Every topic commit is final now; doc edits go into the `Prepare release` commit.
- `python3 -I scripts/release-notes.py` writes `CHANGELOG.md` from the commit messages (`# What's new`, then `## Features` and `## Bug fixes`). It must match the changelog the user approved; never edit the file by hand.
- Commit `CHANGELOG.md`, the doc edits and changed screenshots, staged by path, with a message file (in the mktemp folder) holding exactly: subject `Prepare release X.Y.Z`, a blank line, one body sentence, a blank line, `Release-Notes: skip`. Then `python3 -I scripts/release-notes.py --check` (exit 1: stale, 2: git error; `scripts/test.sh` does not run it).
- `scripts/check.sh` must pass on the final tree, never `--no-verify`. A failure caused by the step-6 edits is fixed and amended into the `Prepare release` commit (`git commit --amend --no-edit`). Any other failure existed at the original HEAD: stop and report it; nothing is pushed.

## 7. Push, wait and tag

```sh
git fetch origin
printf 'y\n' | scripts/release.sh <bump>
```

- It re-checks `origin`, runs the pre-push hook (the full check), pushes `main`, waits up to 30 minutes for the `check` run on that commit, and only when it passes tags `X.Y.Z` and pushes the tag. Run it in the background. A non-zero exit or no `OK: pushed X.Y.Z.` line: stop and report its last lines; never retry with `--no-verify` or push or tag by hand.
- When CI fails, `main` is pushed but nothing is tagged or published. Stop and report the failing step (`gh run view <id> --log-failed`). After a rerun or a fix the user agrees to, run the same command again: the version is still free.
- After the tag, wait for the `release` run it triggers (`gh run list --limit 4`), polling every 20 to 30 s for up to about 10 minutes.
- Confirm the release with `gh release view X.Y.Z --json tagName,publishedAt,assets` (the zip `KlausisLittleHelpers-X.Y.Z.zip`).

## 8. Clean up and report

- Only after the release is published: `git branch -D <backup>`, then `git branch --list 'backup/pre-release-*'` must be empty of it.
- Report once: the new commits, the tag and its release time and assets, that the backup branch is gone, and the check results. Tell the user to paste `docs/curseforge.md` into the CurseForge project description, which has no API for it. When screenshots changed, name them so the user can upload them to CurseForge and Wago.
