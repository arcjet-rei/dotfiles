---
name: audit-memory
description: "Use to audit the stores that carry Claude's memory into sessions (~/.claude/CLAUDE.md, user skills, the repo CLAUDE.md and its imports, project memory stores, active-tasks notes) for load cost, staleness, misplacement, duplication and orphaned stores. Report-only until Rei approves."
disable-model-invocation: true
---

# Memory audit

Audit the stores that carry Claude's memory into sessions in this repo. Work in
**read-only** mode for the whole first pass: inspect and report, propose
changes, but **do not edit, move, or delete anything until I approve**.

**First, read `~/.claude/skills/distill/references/memory-stores.md`.** It holds
the store map, scope test, format rules and always-loaded budget this audit
checks against.

## Step 1 — Inventory

For every file below, report its path, token estimate (characters ÷ 4, from
`wc -m`), loading (always / description-only / on demand) and, for memory
files, `metadata.type`. Give `MEMORY.md` its line count as well.

- `~/.claude/CLAUDE.md`.
- `~/.claude/skills/*/SKILL.md` that we maintain (skip the not-ours-to-edit
  skills in the store map), with each description's token estimate.
- The repo `CLAUDE.md` and every file it pulls in with `@path`, recursively
  (here, `AGENTS.md`). Report each file's own tokens and the total each one
  loads: a one-line `@AGENTS.md` can bring in tens of thousands of tokens.
- `~/.claude/notes/active-tasks.md`: entries and their dates.
- Every project memory store under `~/.claude/projects/*/memory/`: `MEMORY.md`
  and each topic file. Inventory and orphan-sweep all of them, but assess the
  content (Step 2) only of this repo's store and the user-level files above;
  another repo's store is audited from a session in that repo.
- `~/.claude/memory/` and `~/.claude/rules/`: if either exists, flag it (see the
  store map).

Check link integrity across project memory: extract every `[[name]]` and every
frontmatter `name:`. List each link that matches no memory, and mark it as a
placeholder for a memory not yet written, or a near miss of an existing name
(hyphen against underscore, a `name:` that differs from its filename stem).
Only a near miss is a bug.

**Orphan sweep.** A store directory name is the worktree path with `/` replaced
by `-`, which is ambiguous: a path that contains a literal hyphen un-mangles
wrong, so rebuilding the path from the name reports live stores as dead. Never
call a store orphaned from its name alone.

- `-mnt-mac-*` stores come from a dev VM, where `/mnt/mac` is the Mac's disk.
  A worktree under `/mnt/mac/Users/rei/…` (seen from a VM) is the same
  directory as `/Users/rei/…` (seen from the Mac), and outlives the VM that made
  it. The `-mnt-mac-…-phi-vs-pii-arcjet` store was called orphaned on
  2026-11-17 while its worktree was checked out and in use.
- For each store, confirm the directory is missing at every place it could be
  mounted, and treat a transcript modified in the last few days as a sign of
  life.
- List the stores you could not resolve rather than guessing.
- Store directories start with `-`, which the Mac's `find` (bfs) reads as an
  option, and a store with no transcripts makes a zsh glob fail with
  `no matches found`. Prefix paths with `./` and avoid bare globs:

  ```bash
  cd ~/.claude/projects && for d in */; do d=${d%/}; [ -d "./$d/memory" ] || continue
    t=$(ls -t "./$d" 2>/dev/null | grep '\.jsonl$' | head -1)
    echo "$(ls -A "./$d/memory" | wc -l | tr -d ' ') entries | last ${t:+$({ stat -c %y "./$d/$t" 2>/dev/null || stat -f %Sm -t %F "./$d/$t"; } | cut -c1-10)} | $d"
  done
  ```

## Step 2 — Flag issues

Mark each finding with the criterion it fails:

1. **Load cost and truncation.** Measure against the always-loaded budget in the
   store map. Flag `~/.claude/CLAUDE.md` above ~3,000 tokens, `MEMORY.md` at
   ~180 lines or more, and skill descriptions that are long for what they
   trigger. Report the repo `CLAUDE.md` total with its imports, and name its
   most expensive sections. Flag long always-loaded files whose most important
   rule sits deep in the middle.
2. **Staleness.** Entries that may no longer hold, especially `project`
   memories, host or version facts, and `active-tasks.md` entries. Check each
   against the code, git state and the machine where you can, and say whether
   it still looks true.
3. **Derivable content.** Anything reconstructable from the code, `AGENTS.md`,
   a CLAUDE.md, `docs/` or git history. Flag for removal.
4. **Wrong scope.** Apply the scope test. A fact in a live project store that is
   true of the repo or of me, rather than of this checkout, is one
   `dev destroy` from gone: move it to `~/.claude/CLAUDE.md`, a skill, or the
   repo. Repo-specific detail in a user store moves to the repo.
5. **Wrong store or form.**
   - always/never rules → `~/.claude/CLAUDE.md` or `AGENTS.md`
   - conditional or multi-step procedures in an always-loaded file → a skill
   - architecture or design reasoning → `docs/` or an ADR
   - hard must-never or must-always rules → a hook
   - pending work in memory or CLAUDE.md → Linear; a settled decision in
     Linear or `active-tasks.md` → `AGENTS.md`, `docs/` or an ADR
6. **Format.** Skills whose `name` doesn't match the directory, or whose
   description wouldn't load on the task or symptom it covers. Memory files
   whose `name` doesn't match the filename stem, whose filename prefix or
   `metadata.type` doesn't fit the content (a lasting preference filed as
   `project`, a correction filed as `reference`), or that lack a `MEMORY.md`
   pointer. `feedback` and `project` memories without their **Why:** and
   **How to apply:** lines. Link near misses from Step 1.
7. **Duplication or conflict.** The same fact in several stores, or two entries
   that contradict each other. Cross-store copies drift apart silently: keep the
   authoritative copy and leave at most a one-line pointer.
8. **Sensitive content.** Secrets, credential structure, personal details
   (email addresses, account IDs), or content a connector returned.

## Step 2b — Triage every orphaned store

An orphaned store is work, not a line in the report. Read each file in it and
assign:

- **promote**: to `~/.claude/CLAUDE.md` or a named skill (say which, and show
  the text);
- **fold**: into an existing file in a live store; or
- **delete**: workspace-local, or overtaken by events.

Verify before promoting: an orphaned fact can be months old, and its PR numbers,
versions and file paths have moved.

## Step 3 — Report

One table, one row per finding:

| File | Entry (short quote or line ref) | Issue | Recommended action | Rationale |

Action verbs: **keep**, **trim**, **rewrite**, **move → <destination>**,
**re-type → <type>**, **merge**, **delete**.

Then give:

- a one-line health summary per always-loaded file (token estimate including
  imports against its threshold; `MEMORY.md` in lines), and
- for every trim, rewrite, merge or move, the exact replacement text or new
  file.

Before proposing a Linear issue, search Linear with `list_issues` and cite an
existing issue instead of filing a duplicate.

## Step 4 — Apply (only after I say so)

Wait for approval, then apply only the approved changes. Copy each file before
editing it, and show a diff against the copy afterwards.

- Update `MEMORY.md` pointers in the same pass as any memory file change.
- Update "Last verified" in any CLAUDE.md you change.
- Run `chezmoi managed` and check every file you are about to edit against it. For
  a managed file, edit the source under `~/.local/share/chezmoi`, then
  `chezmoi apply`; an edit to the deployed copy is reverted on the next apply.
- Keep `~/.claude/CLAUDE.md` under ~3,000 tokens and `MEMORY.md` under ~150
  lines, with the most important rules near the top. Report each always-loaded
  file's token estimate before and after.
