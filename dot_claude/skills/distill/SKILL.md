---
name: distill
description: "Use at the end of a session to harvest its durable learnings and route each to the right store: ~/.claude/CLAUDE.md, a user or repo skill, AGENTS.md, docs or an ADR, Linear, or project memory. Propose-only until Rei approves."
disable-model-invocation: true
---

# Distill session learnings

Harvest what you learned in **this session** and route each learning to the
durable store where it belongs. Work in **read-only / propose** mode for the
whole first pass: inspect, draft, and show me the changes, but **do not edit,
create, move, or delete anything until I approve**.

This is the outward companion to `/audit-memory`: `/distill` moves new knowledge
from the session into the stores, and `/audit-memory` then prunes and maintains
them. Run them back to back at the end of a session, distill first.

**First, read `references/memory-stores.md`** (next to this file). It holds the
store map, scope test, format rules and always-loaded budget that Steps 2 to 4
depend on.

## Step 1 — Extract

Review the session and list every durable thing you learned that is not already
captured somewhere. For each, write one line: the learning, and where it came
from (a bug you hit, a correction I gave, an invariant you found, an external
fact).

If `/distill` already ran in this session, review only what happened after it.

Leave out:

- Anything reconstructable from the code, `AGENTS.md`, `docs/`, an ADR, or git
  history.
- Anything that only mattered to this conversation and won't recur.
- What a `--help`, a schema dump or an existing doc already says.
- Status that will be out of date within days.

Before keeping a learning, search for it in every store, not just memory:
`~/.claude/CLAUDE.md`, `~/.claude/skills/*/SKILL.md`, the repo's `AGENTS.md`,
`.claude/skills/` and `docs/adrs/`, and the project memory directory. A near
duplicate under a different name is the common case.

Verify each checkable claim as you record it (see "Verify before recording" in
the store map). Call out any existing memory, skill line or CLAUDE.md rule that
this session proved **wrong**, and any claim you made earlier in the session that
later turned out wrong, so that it is not recorded.

If nothing durable was learned, say so and stop. Do not manufacture findings.

## Step 2 — Route each learning

Apply the scope test from the store map first, then assign exactly one
destination and say why:

1. **`~/.claude/CLAUDE.md`**: true in any repo or about me, and it must fire
   with no cue.
2. **A user skill** (`~/.claude/skills/<name>/`): true in any repo, but only
   worth reading for a certain task or symptom. Name the skill to edit; prefer
   an existing one over a new near duplicate.
3. **`AGENTS.md`**: a durable always/never contract for everyone working in this
   repo.
4. **A repo skill** (`.claude/skills/<name>/`): a multi-step procedure specific
   to this repo.
5. **`docs/` or a README**: architecture, data flow, or the reasoning behind a
   design. When a rule needs a long explanation, propose the short rule for
   `AGENTS.md` or CLAUDE.md and the long form here, cross-referenced.
6. **An ADR**: a decision that sets or changes architectural direction. Name any
   existing ADR that needs a cross-reference; never edit a historic one.
7. **Linear**: a follow-up, deferred fix or known gap. Search with
   `list_issues` first, and name the project the issue goes in.
8. **`~/.claude/notes/active-tasks.md`**: status worth keeping for a few days.
9. **Project memory**: true only of this checkout, and cheap to lose. Give
   `metadata.type` and the target file, new or existing.

Repo changes (3 to 6) go through a branch and PR; say so in the action.

If a learning belongs in two places, split it (short rule plus long
explanation) instead of copying the same text into both.

## Step 3 — Report

Output one table, one row per learning:

| Learning | Source | Destination | New or existing target | Proposed action |

Action verbs: **add**, **update**, **rewrite**, **create**, **delete**,
**cross-reference**, **skip** (with the reason).

Then, for every add, update, rewrite or create, show the exact proposed text:
the CLAUDE.md bullet, the skill edit (with frontmatter for a new skill), the
`AGENTS.md` or docs paragraph, the Linear issue title and body, or the full
memory file plus its one-line `MEMORY.md` pointer.

Flag any learning that should be enforced by a **hook** (a hard must-always or
must-never rule) rather than filed as text.

Report each always-loaded file you would change with its token estimate now and
after the change, against the budget in the store map. For an `AGENTS.md` edit,
also give what it adds to the total the repo `CLAUDE.md` imports.

If an addition would take an always-loaded file over its budget, include in the
same proposal the trim that brings it back under: a bullet to shorten, merge or
move to a skill. Do not leave the overrun for the next `/audit-memory`.

## Step 4 — Apply (only after I say so)

Wait for approval, then apply only the approved changes. Copy each file before
editing it, and show a diff against the copy afterwards.

- Memory file added or changed: update `MEMORY.md` in the same pass.
- CLAUDE.md changed: update its "Last verified" date.
- Run `chezmoi managed` and check every file you are about to edit against it. For
  a managed file, edit the source under `~/.local/share/chezmoi`, then
  `chezmoi apply`; an edit to the deployed copy is reverted on the next apply.
- Repo changes: follow the repo's issue, branch and PR process; don't commit
  them to whatever branch is checked out.
- Report each always-loaded file's token estimate before and after.
