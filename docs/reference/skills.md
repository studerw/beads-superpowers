---
sidebar:
  order: 1
description: Every skill in beads-superpowers, what starts it, what you get, and where it waits for you.
---

# Skills

A skill is a set of steps that your agent follows for one kind of work. Find yours below, by what you want to do.

![Design skills pass a design to the plan and build skills, which pass code to the check and finish skills, which pass lessons to the remember skills. The fix skills pass the cause of a problem to the build skills. You start three skills yourself](../assets/reference/skills.svg)

## How a skill starts

- By itself (when workflow mode is `on`): before each piece of work, the agent looks for a skill that fits. New sessions start in ad-hoc mode (`off`) by default; say `"workflow on"` to enable auto-routing (see [Settings](settings.md#workflow-mode-off-by-default)).
- By its name (works in both `on` and `off` modes): on Claude Code, type `/beads-superpowers:stress-test`. On another agent, ask for the skill by name.
- Not at all: say "skip brainstorming", and the agent does. It never skips a security check.

If you installed with `npx`, the names have no `beads-superpowers:` in front.

`using-superpowers` is not in the tables. It opens each session, and tells the agent to use the rest.

## A. Design

| Skill | Starts when | What you get | It waits for you |
|---|---|---|---|
| `brainstorming` | You ask for something new, or a change | An agreed design. For larger work, a spec file | At the design, and at the spec |
| `stress-test` | You pick it at the spec or the plan, or say "poke holes in this" | A stronger document, with each decision written down | At each point |
| `research-driven-development` | You ask "what is X", or "compare A and B" | A file of findings with sources | No |

## B. Plan and build

| Skill | Starts when | What you get | It waits for you |
|---|---|---|---|
| `writing-plans` | You approve a spec | A plan file, with a test for each task | At the plan, then for who builds |
| `subagent-driven-development` | You choose many agents | Each task built by one agent and reviewed by another | When only you can decide |
| `executing-plans` | You choose this session | Every task built here, then one review | When only you can decide |
| `test-driven-development` | Code is about to change | A test that failed first, then the code | No |
| `dispatching-parallel-agents` | Two or more tasks do not depend on each other | Several agents at work at once | No |
| `using-git-worktrees` | Work needs its own space | A second folder on its own branch | Before it makes one that you asked for |

## C. Check and finish

| Skill | Starts when | What you get | It waits for you |
|---|---|---|---|
| `requesting-code-review` | A task or a feature is built | Problems, sorted by how serious they are | No |
| `receiving-code-review` | Review comments arrive | Each comment checked against the code, then a fix or a reason | When a comment is unclear |
| `verification-before-completion` | The agent is about to say "done" | The command that proves it, and its output | No |
| `document-release` | The code is ready to merge | Docs that match the change | Before a larger rewrite, or a new version number |
| `finishing-a-development-branch` | The work is proven, or the session ends | A merge, a pull request, or a branch kept for later | For which of the three |

## D. Fix

| Skill | Starts when | What you get | It waits for you |
|---|---|---|---|
| `systematic-debugging` | A test, a build or the program fails | The root cause, then the fix | When three fixes have failed |
| `diagnosing-superpowers` | You ask why a session went badly | [A report, with proof](../guides/find-what-went-wrong.md) | For what you expected, and before anything is sent |

## E. Remember

| Skill | Starts when | What you get | It waits for you |
|---|---|---|---|
| `memory-curator` | You say yes to its offer, or say "clean up memories" | Fewer, clearer memories | Before it changes any |
| `project-init` | The task database is missing or broken | A database that works, and a backup | Before a step that you cannot undo |

## F. Start yourself

| Skill | Run it when | What you get |
|---|---|---|
| `getting-up-to-speed` | Each session starts | Where the project stands. It then waits for you to pick the work |
| `session-handoff` | You stop with work unfinished | A file that the next session reads |
| `bd-worktree` | You want a second session on the same project | A second folder that shares your tasks |

## Skills and beads: who reads and writes what

Every skill interacts with `.beads/` differently: some only read, some open a single session bead, and the two execution skills import entire epic-and-task graphs:

| Skill | Reads from `bd` | Writes to `bd` | Git / worktree changes | Standalone while `off`? |
|---|---|---|---|---|
| `using-superpowers` | Reads `<beads-context>` injected by hook | None directly; enforces `bd` over in-session TODOs | None | Only when `"workflow on"` runs |
| `getting-up-to-speed` | `orient.sh`: counts, `ready`, `in_progress`, `blocked`, `memories --json`, `show` top 3 | None on read path (`--claim` forbidden); optional `remember` / `forget` of old `continuation-*` at close | Archives consumed `.internal/handoff/*.md` only | Yes |
| `brainstorming` | KB check: `list --label`, `search`, `memories`, `show` | `create` `Brainstorming:` task (or 1 bounded task), `close` on approval; optional `decision` `kb` bead or `remember` at Capture gate | Writes/commits `.internal/specs/*.md` | Yes |
| `stress-test` | Reads target spec/plan | `create` `Stress-test:` chore, `update --claim`, optional `note`, `close` with branch count; optional Capture gate | Edits spec/plan inline or writes `.internal/stress-tests/` | Yes |
| `writing-plans` | KB check: `list --label`, `search`, `memories`, `show`; `lint` / `ready --explain` once epic exists | None during drafting (execution skill creates the epic/tasks); optional Capture gate | Writes `.internal/plans/*.md` | Yes |
| `subagent-driven-development` | `ready --parent`, `list --parent`, `show`, `swarm validate` | `create` epic, `import -` tasks, `batch` edges, `update --claim`, `heartbeat`, `note`, `close --reason`, blocker beads if rounds trip | Creates epic and per-task `bd worktree`s, task commits, merges task branches into epic branch | Yes (needs a plan) |
| `executing-plans` | `list -t epic`, `ready --parent`, `list --parent` | Same epic/task creation, claims, heartbeats, notes, `close --reason` (runs tasks inline) | Creates epic `bd worktree`, commits per task | Yes (needs a plan) |
| `using-git-worktrees` | `worktree list`, `worktree info` | `update --claim` before creating worktree; `worktree create` / `worktree remove` | Creates/removes `.worktrees/<name>` and updates `.gitignore` | Yes |
| `bd-worktree` | `worktree list` | `worktree create` / `worktree remove` | Creates a sibling worktree sharing the beads DB | Yes (human-invoked only) |
| `test-driven-development` | None | None (optional `remember` at close) | Writes tests and implementation inside active branch | Yes |
| `systematic-debugging` | KB check: `list --label`, `search`, `memories`, `show`, `ready --explain` | `create` bug bead when unfiled; optional `remember` | Reproduces and fixes bug on branch | Yes |
| `diagnosing-superpowers` | Reads session transcripts and local state | None | Writes report to `~/.beads-superpowers/` | Yes |
| `requesting-code-review` | None | None (optional `remember`; caller ledgers findings) | None (reviewer is read-only) | Yes |
| `receiving-code-review` | None | None (optional `remember` / `forget`) | Applies verified review fixes on branch | Yes |
| `verification-before-completion` | None (runs shell tests/commands) | Gates `close --reason` + `note` with command output | None | Yes |
| `finishing-a-development-branch` | `find-duplicates`, `list --parent` | `close`, `epic close-eligible`, optional follow-up bead, `dolt push`, `worktree remove --merged-into` | Executes chosen finish option (local merge, push + PR, or keep) and cleans up merged `.worktrees/` | Yes |
| `dispatching-parallel-agents` | `ready --parent`, `merge-slot` | None directly (orchestrator manages claims/closures) | Per-task `bd worktree`s (max 5) | Yes |
| `research-driven-development` | KB check: `list --label`, `search`, `memories`, `show` | `create` `Research:` task, `update --claim`, `close`, plus deferred `kb` research bead (`--defer 2099-01-01`) | Writes `.internal/research/*.md` | Yes |
| `document-release` | `list --status`, `find-duplicates` | `create` `Docs:` chore, `close` with audit evidence | Updates README/docs in a dedicated `docs:` commit | Yes |
| `session-handoff` | `count --by-status`, `ready`, `blocked`, `memories` | `remember --key continuation-<date>-<topic>` | Writes `.internal/handoff/*.md` | Yes (human-invoked only) |
| `memory-curator` | `memories --json`, `list --label`, `search`, `show` | `create`/`close` curation chore; `remember`, `forget`, `create` deferred `kb` beads (after approval) + `dolt push` | None | Yes |
| `project-init` | `doctor`, `config`, `status` | `init --skip-agents` / `bootstrap` / `doctor --fix` / recovery commands | Configures `.beads/` | Yes |

## See the task commands

`bd human` lists the commands for your tasks, for the version of bd that you have.
