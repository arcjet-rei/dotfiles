# Auto-Memory Audit

Audit your own auto-memory for this project. Work in **read-only** mode for the whole
first pass — inspect and report, propose changes, but **do not edit, move, or delete
anything until I approve**.

## Step 1 — Inventory (do this first)

- View the project store at `~/.claude/projects/<this-project>/memory/`, including its
  `MEMORY.md` index. There is no global memory store — the global-scope equivalent is
  `~/.claude/CLAUDE.md`, so read that too and treat it as an always-loaded file.
- **Orphan sweep.** A store directory is the worktree path with `/` replaced by `-`, which
  is ambiguous: a path containing a literal hyphen un-mangles wrong, so naive
  reconstruction reports live stores as dead. Never call an orphan from the name alone.
  `-mnt-mac-*` is a destroyed dev-VM worktree and is always orphaned. For every other
  store, confirm the directory is genuinely missing, and list the ones you could not
  resolve rather than guessing.
- For each file, report: path, line count, declared frontmatter type
  (user / feedback / project / reference, or none), and whether it is always-loaded
  (index / always-on) or on-demand.
- Verify cross-link integrity: extract every `[[name]]` and every frontmatter `name:`,
  and report links that resolve to no memory. Slug-convention drift (hyphens vs
  underscores, or a `name:` that doesn't match its filename stem) breaks these silently.

## Step 2 — Flag issues

Evaluate every file and every entry against these criteria, and mark each finding with
the criterion it fails:

1. **Truncation risk.** Any always-loaded file — especially `MEMORY.md` — at or above
   ~180 lines. Note that MEMORY.md over ~200 lines is silently truncated, so treat
   anything approaching that as urgent. Also flag long always-loaded files where the
   most important rule sits deep in the middle ("lost in the middle").
2. **Staleness.** Entries — especially `project`-type ones (active decisions, time
   constraints, "currently doing X") — that may no longer hold. Where you can, check the
   entry against the current code and recent git state, and say whether it still looks
   true or is likely stale.
3. **Derivable content.** Anything reconstructable from the codebase or from AGENTS.md/CLAUDE.md
   (directory layouts, dependency lists, obvious conventions, stack facts). Memory should
   only hold things that are NOT deducible elsewhere. Flag these for removal.
4. **Misplacement.** Entries that belong somewhere else:
   - broadly-applicable, durable "always do X" rules → AGENTS.md/CLAUDE.md
     (`~/.claude/CLAUDE.md` when the rule should outlive this project or workspace)
   - architecture, data flow, type models, or the reasoning behind a design →
     a relevant design doc in docs/
   - conditional / multi-step workflows that only matter sometimes → a skill or a
     path-scoped rule
   - hard "must never / must always" rules that need enforcement → a hook
     For each, say where it should live and why.
5. **Wrong type.** Entries whose frontmatter type doesn't match their content, since the
   type governs when you actually load them (e.g. a durable preference filed as `project`,
   or a correction filed as `reference`).
6. **Duplication / conflict.** The same fact in multiple memory files, or two entries that
   contradict each other — and also the same fact in memory *and* in `~/.claude/CLAUDE.md`,
   a skill, or `AGENTS.md`. Cross-store duplicates drift apart silently: keep the
   authoritative copy and leave at most a one-line pointer.
7. **Sensitive content.** Anything that looks like a secret, credential structure, or
   internal detail that shouldn't be persisted or committed to git.
8. **Workspace-fragile.** A fact in a *live* project store that is true of the repo or of
   me rather than of this checkout — one `dev destroy` from gone. Route it out to
   `~/.claude/CLAUDE.md`, a skill, or the repo itself. Same test as `/distill` Step 2.

## Step 2b — Triage every orphaned store

An orphaned store is work, not a line in the report. Read each file in it and assign:
**promote** (to `~/.claude/CLAUDE.md` or a named skill — say which, and show the text),
**fold** (into an existing file in a live store), or **delete** (workspace-local, or
overtaken by events). Verify before promoting: an orphaned fact is months old, and its PR
numbers, versions and file paths have moved.

## Step 3 — Report

Output a single table with one row per finding:

| File | Entry (short quote or line ref) | Issue | Recommended action | Rationale |

Use these action verbs: **keep**, **trim**, **rewrite**, **move → <destination>**,
**re-type → <type>**, **merge**, **delete**.

Then give me:

- a one-line health summary per always-loaded file (line count vs. the ~200 ceiling), and
- for every **trim** / **rewrite** / **merge**, the proposed replacement text, so I can
  see exactly what the file would look like after.

## Step 4 — Apply (only after I say so)

Wait for my approval. When I confirm, apply only the approved changes, keep each
always-loaded file under ~150 lines with the most important rules near the top, and show
me a diff of what you changed.
