# Distill Session Learnings

Harvest what you learned in **this session** and route each learning to the durable
store where it belongs. Work in **read-only / propose** mode for the whole first pass —
inspect, draft, and show me the changes, but **do not edit, create, move, or delete
anything until I approve**.

This is the _outward_ companion to `/audit-memory`: `/distill` moves new knowledge from
the session into the stores; `/audit-memory` then prunes and maintains those stores. Run
them back-to-back at the end of a session — distill first, audit second.

## Step 1 — Extract (do this first)

Review the session transcript and list every durable thing you learned that is NOT
already captured somewhere. For each, write one line: the learning, and where it came
from (a bug you hit, a correction I gave, an invariant you discovered, an external fact).

Explicitly exclude:

- Anything reconstructable from the code, `AGENTS.md`, design docs in docs/, or git history.
- Anything that only mattered to this one conversation and won't recur.
- Restatements of things a `--help`, schema dump, or existing doc already says.

Before writing anything down, grep for the fact in every store, not just memory:
`~/.claude/CLAUDE.md`, `~/.claude/skills/*/SKILL.md`, this repo's `AGENTS.md` and
`docs/adrs/`, and the project memory store. A near-duplicate under a different name is
the common case, not the exception.

**Verify every checkable claim at the moment you record it.** PR and issue state, whether
a skill or doc you are pointing at exists yet, versions, file paths. A distilled fact
outlives the session that produced it, and a wrong one is worse than none because it reads
as authoritative later. Prefer the durable residue over the status snapshot: "X is the
verifier for model dep updates" survives, "PR #123 is still open" rots within days.

If nothing durable was learned, say so and stop — do not manufacture findings.

## Step 2 — Route each learning

**First, apply the durability test — before picking a destination.** Ask *where is this
still true?*

- True in any repo, or about me and how I work → `~/.claude/CLAUDE.md`, or an on-demand
  skill if it needs a trigger to be worth loading.
- True of this repo, for everyone who works on it → the repo's `AGENTS.md`, `docs/`, or an
  ADR — checked in, so it survives every workspace.
- True only of this checkout, right now → project memory.

Project memory is keyed to the worktree path, so a dev-VM store dies with `dev destroy`.
Treat it as the **lose-by-default** store: route a learning there only when losing it costs
nothing. Inside a dev VM (`/mnt/mac/…`) the bar is higher still — nothing you want next
month goes there.

Then assign every extracted learning to exactly one destination, and say why:

1. **AGENTS.md / repo CLAUDE.md** — a broadly-applicable, durable "always / never"
   principle or contract that binds future work across the project. General principles only.
   Route to **`~/.claude/CLAUDE.md`** instead when the rule is about me, my working habits,
   or anything that must hold across every project and outlive a workspace.

   `~/.claude/CLAUDE.md` holds only what must fire with no cue. If the learning needs a
   trigger to be worth reading ("before rebasing a stack", "before running a repo gate"),
   it belongs in the matching skill under `~/.claude/skills/`, with at most a one-line
   pointer in CLAUDE.md. Check the existing skills before proposing a new one.
2. **DESIGN_NOTES.md** (or the project's architecture docs) — architecture, data flow,
   type models, pipeline integration, or the _reasoning behind_ a design. Details that are
   too specific or too long for CLAUDE.md live here. When a learning is a rule in
   CLAUDE.md whose full explanation belongs elsewhere, propose the short rule for
   CLAUDE.md and the long form for DESIGN_NOTES.md, cross-referenced.
3. **A skill** — a conditional or multi-step _operational_ procedure that only applies in
   certain situations (running a tool against prod, a recurring workflow). Name the exact
   skill to update or the new skill to create, and whether it already exists. Prefer
   editing an existing skill over creating a near-duplicate.
4. **An ADR** — a decision that supersedes or establishes architectural direction. Note if
   an existing ADR must be updated with a cross-reference.
5. **Memory** — a fact about me, my preferences, feedback you received, or active-project
   state that isn't derivable from the repo. Give the frontmatter `type`
   (user / feedback / project / reference) and the target file (new or existing). Prefer
   updating an existing memory file over creating a duplicate; call out any that this
   session proved **wrong** and should be deleted.

   Set `name:` to the filename stem exactly, and make the filename prefix match the type
   (`feedback_`, `project_`, `reference_`, `user_`). Every `[[link]]` you write must
   resolve to an existing `name:` — links are matched literally, so hyphen/underscore
   drift breaks them silently. Memory files are user-visible text: they/them for anyone
   whose pronouns haven't been stated, teammates and reviewers included.

If a learning genuinely belongs in two places (e.g. a CLAUDE.md rule + a DESIGN_NOTES.md
explanation), say so and split it — don't duplicate the same text into both.

## Step 3 — Report

Output a single table, one row per learning:

| Learning | Source | Destination | New or existing target | Proposed action |

Use these action verbs: **add**, **update**, **rewrite**, **create**, **delete**,
**cross-reference**, **skip** (with reason).

Then, for every **add / update / rewrite / create**, show the exact proposed text — the
new AGENTS.md/CLAUDE.md bullet, the docs paragraph, the skill edit, or the full memory
file (frontmatter + body + the one-line `MEMORY.md` index pointer). I want to see exactly
what each file will look like before I approve.

Flag any learning that looks like it should instead be enforced by a **hook** (a hard
"must always / must never" rule), and say so rather than filing it as a soft memory.

## Step 4 — Apply (only after I say so)

Wait for my approval. When I confirm, apply only the approved changes and show me a diff.
For any memory file you add or change, update the `MEMORY.md` index in the same pass. For
any CLAUDE.md change, update its "Last verified" date. Keep every always-loaded file
(CLAUDE.md, MEMORY.md) lean — most-important rules near the top.
