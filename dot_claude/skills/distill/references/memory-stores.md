# Memory stores: layout and routing

Shared by `/distill` (routing new learnings) and `/audit-memory` (inventory and
placement checks). Keep this file the single source for the store map.

## Store map

| Store | Scope | Loading | Holds |
| --- | --- | --- | --- |
| `~/.claude/CLAUDE.md` | every project, on the Mac and in dev VMs (symlinked in) | always, in full | Only what must fire with no cue: who Rei is, how Rei works, teammate pronouns, cross-project rules |
| `~/.claude/skills/<name>/SKILL.md` (the ones we maintain) | every project | description always; body when invoked | Procedures and traps that need a trigger: repo gates, stacks and CI, dev VMs, test rigor, writing. CLAUDE.md names them in one line at most |
| `~/.claude/notes/active-tasks.md` | every project | on demand | Short-lived status, rewritten freely. Never a fact meant to last |
| `<repo>/AGENTS.md` (the repo `CLAUDE.md` imports it with `@AGENTS.md`) | this repo, everyone who works on it | always, in full | Repo contracts, hard boundaries, the validation matrix. Changed through a PR |
| `<repo>/.claude/skills/<name>/SKILL.md` | this repo | description always; body when invoked | Repo procedures (`coding-agent-hooks`, `guard-rego-policies`, `using-git`). Changed through a PR |
| `<repo>/docs/`, package `README.md` files | this repo | on demand | Architecture, data flow, operational detail, the reasoning behind a design |
| `<repo>/docs/adrs/` | this repo | on demand | Decisions. Never edit a historic ADR: write a new one that supersedes or amends it. Load `arcjet-writing-and-adrs` first |
| Linear | the team | on demand | Pending work: follow-ups, deferred fixes, known gaps. Every issue gets a project |
| Notion / Google Docs | the team | on demand | Reference and analysis documents (Notion) and policy documents (Google Docs), written only when Rei asks for one. Not agent memory |
| `~/.claude/projects/<mangled-path>/memory/` | this checkout, this machine | `MEMORY.md` index every session (truncated past ~200 lines); topic files recalled on demand | Facts about Rei, Rei's feedback, project state and external pointers that no repo or CLAUDE.md records |

Project memory is **lose-by-default**. The store is keyed by the worktree path
(every `/` turned into `-`), so a store made inside a dev VM dies with
`dev destroy`, and one made for a deleted worktree is orphaned. Route a learning
there only when losing it costs nothing.

**Not used here:** `~/.claude/memory/` (Claude Code does not load it) and
`~/.claude/rules/` (this setup keeps cross-project rules in CLAUDE.md and
skills). If either appears, its contents belong in CLAUDE.md or a skill.

**Not ours to edit:** `~/.claude/skills/synced/`, `smithery-ai-cli` (a third-party
skill), `asd-ste100` (a third-party clone), and plugin skills under
`~/.claude/plugins/`. `~/.agents/skills` is a symlink to `~/.claude/skills`, not a
separate store.

**Managed by chezmoi:** `distill` (including `references/memory-stores.md`) and
`audit-memory`, among others. `chezmoi managed` is the authority: check it before
editing any file under `~/.claude/` or a dotfile, edit the source under
`~/.local/share/chezmoi`, and run `chezmoi apply`.

## Scope test

Ask where the learning is still true.

- **In any repo, or about Rei and how Rei works**: `~/.claude/CLAUDE.md` if it
  must fire with no cue; otherwise the skill whose trigger fits, with at most a
  one-line pointer in CLAUDE.md. Check the existing skills before proposing a
  new one.
- **In this repo, for everyone who works on it**: `AGENTS.md`, `docs/`, an ADR
  or a repo skill. These are checked in, so they survive every workspace.
- **Only in this checkout, right now**: project memory. Inside a dev VM
  (`/mnt/mac/…`), nothing meant to last until next month goes there.
- **Work still to do**: a Linear issue, never a `project` memory.
- **Status that will change within days**: `~/.claude/notes/active-tasks.md`.

## Format rules

- **Skills:** frontmatter `name` matching the directory, and a `description`
  that names the task or quotes the exact error text that should load it. A
  skill only Rei starts gets `disable-model-invocation: true`.
- **Project memory files:**
  - Frontmatter `name` equal to the filename stem, a one-line `description`
    (used for recall), and `metadata.type`: `user`, `feedback`, `project` or
    `reference`. The filename prefix matches the type (`user_`, `feedback_`,
    `project_`, `reference_`).
  - One fact per file. `feedback` and `project` bodies follow the fact with a
    `**Why:**` line and a `**How to apply:**` line.
  - Dates are absolute (2026-12-07, not "Thursday").
  - Each file gets a one-line pointer in `MEMORY.md`:
    `- [Title](file.md) — hook`. `MEMORY.md` has no frontmatter and holds no
    memory content.
- **Links:** `[[name]]` matches a memory's `name:` literally, and resolves only
  within project memory. A link to a memory not yet written is allowed: it marks
  one worth writing. A near miss (hyphen against underscore, a `name:` that
  differs from its filename stem) is a bug. From CLAUDE.md and skills, refer to
  a skill by name and a file by path.
- **Never store:** anything the repo, a CLAUDE.md or git history already
  records; the content a connector or MCP server returned (store only a bare
  pointer, plus any decision Rei made about it); secrets or credential
  structure; personal details such as email addresses.
- **People:** they/them for anyone whose pronouns are not stated in
  `~/.claude/CLAUDE.md`. Memory files and skills are user-visible text.
- **Non-breaking spaces** are blocked on write by a hook; `arcjet-repo-gates`
  says how to clean one up.
- **"Last verified":** update the date in any CLAUDE.md you change.

## Always-loaded budget

Measure in tokens (characters ÷ 4, from `wc -m`), not lines: line length varies
widely, and an `@` import never shows in a line count.

| File | Threshold |
| --- | --- |
| `~/.claude/CLAUDE.md` | ~3,000 tokens |
| Repo `CLAUDE.md` | report the total with every `@` import, recursively; name its most expensive sections |
| `MEMORY.md` | measured in lines: aim under ~150, ~180 is urgent, truncated past ~200 |
| Skill descriptions | always loaded; a long description costs context in every session |

Put the most important rules near the top of an always-loaded file: a rule
buried in the middle of a long one gets missed.

## Verify before recording

A recorded fact outlives the session that produced it, and a wrong one reads as
authoritative later. Check every checkable claim at the moment you write it: PR
and issue state, whether a skill or doc you point at exists, versions, file
paths. Prefer the durable residue ("X is the verifier for model dependency
updates") over the status snapshot ("PR #123 is still open").
