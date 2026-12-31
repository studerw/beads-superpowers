---
sidebar:
  order: 10
description: A 9-iteration multi-harness walkthrough showing how skills and .beads/ evolve together, with an inline Virtual Beads UI Kanban board and DB Inspector after every step.
---

<!-- Role: concrete turn-by-turn walkthrough showing what skills write into .beads/ across a multi-harness feature build. Does NOT belong here: install steps (getting-started.md) or per-skill reference tables (skills.md). -->

# End-to-End Walkthrough: Virtual Beads UI

This imagined build follows one engineer (Sam) creating a small online shop - product catalog, cart, checkout, and admin editing - across three harnesses: Claude Code (`CC`), Codex (`CX`), and Antigravity (`AG`).

After every iteration, a **Virtual Beads UI** shows what is actually stored inside `.beads/` at that moment: a 4-column Kanban board for work beads, plus a **Beads DB Inspector** for the four record kinds that never appear as Kanban cards (dependency edges, active claims and leases, notes and close reasons, persistent memories, deferred knowledge-beads, and handoff pointers). See [Memory & Sessions](memory.md#anatomy-of-the-beads-database) for the schema behind each record kind.

## Reading the Virtual Beads UI

- **Columns:** `OPEN (READY)` matches `bd ready` (open with zero open blockers); `IN PROGRESS` holds claimed work (`--claim`); `BLOCKED` holds open beads waiting on an open `blocks` dependency; `DONE` holds closed beads (older closures compact into `(+N earlier done)` after Iteration 4).
- **Card badges:** `[E]` epic, `[F]` feature, `[T]` task, `[B]` bug, `[C]` chore; `P1`–`P3` priority; `CC` / `CX` / `AG` harness holding the claim; `~4m` remaining local lease TTL refreshed by `bd heartbeat`.
- **DB Inspector markers:** `+` added this iteration, `~` updated this iteration, `✓` closed or promoted this iteration.
- **No secrets in examples or practice:** Sam never stores API keys, passwords, or PII in beads, memories, or handoffs.

## Day 0: project setup

Sam installs `beads-superpowers` in Claude Code, Codex, and Antigravity per [Getting Started](getting-started.md), then initializes the repo and a dedicated private beads remote once from a terminal:

```bash
mkdir shop && cd shop && git init
git remote add origin git@github.com:sam/shop.git
bd init --skip-agents                                             # plugin supplies agent context
bd dolt remote add origin git@github.com:sam/shop-beads.git       # dedicated private beads remote
bd dolt push
```

---

## Iteration 0: casual ad-hoc exploration (workflow mode `OFF`)

Sam opens Claude Code to sanity-check a schema question before starting formal work. Because no `.beads-workflow` file exists yet, `hooks/session-start` resolves mode to **`off`** and injects the compact Ad-Hoc Mode directive instead of `using-superpowers`.

> Should we store product prices as Postgres `NUMERIC` or integer cents for a small shop? Keep it to five lines.

Claude Code answers in five lines (recommending integer cents to avoid rounding drift). It does **not** invoke `research-driven-development`, does **not** create `.internal/research/`, does **not** touch `.beads/PRIME.md`, and runs **zero** `bd` commands.

**Virtual Beads UI — after Iteration 0**
`Harness: Claude Code (CC)` · `Branch: main` · `Workflow mode: OFF (ad-hoc)` · `Skills: none` · `bd writes: none`

```text
┌───────────────────────┬───────────────────────┬───────────────────────┬───────────────────────┐
│ OPEN (READY)          │ IN PROGRESS           │ BLOCKED               │ DONE                  │
├───────────────────────┼───────────────────────┼───────────────────────┼───────────────────────┤
│ (empty)               │ (empty)               │ (empty)               │ (empty)               │
└───────────────────────┴───────────────────────┴───────────────────────┴───────────────────────┘
```

- **Epics & Dependencies:** none
- **Claims, Leases, Notes & Close Reasons:** none
- **Persistent Memories (`bd memories`):** 0 stored
- **Deferred Knowledge-Beads (`kb`):** 0 stored
- **DB Delta:** 0 writes — default-`off` ad-hoc mode kept `.beads/` completely untouched.

---

## Iteration 1: `"workflow on"`, `brainstorming` + `stress-test`, and hand-filing the backlog

Now Sam is ready to build formally in Claude Code:

> workflow on
> Let's build an online shop: catalog, cart, checkout, admin.

1. `"workflow on"` writes `on` to `.beads-workflow` (appending `.beads-workflow` to the path printed by `git rev-parse --git-path info/exclude` if unignored), confirms in one line, loads `using-superpowers`, and checks `bd ready -n 10`.
2. `brainstorming` runs its knowledge check (`KB check: none`), notes that this is four separate features, and proposes building the catalog first. Sam agrees.
3. Sam files the other three features from a terminal so they sit on the backlog immediately, with checkout blocked on cart:

```bash
bd create "Feature: cart" -t feature -p 2 -d "Add and remove products, quantities, totals"   # -> shop-c1
bd create "Feature: checkout" -t feature -p 2                                               # -> shop-c2
bd create "Feature: admin product editing" -t feature -p 3                                  # -> shop-c3
bd dep add shop-c2 shop-c1                                                                  # checkout blocks on cart
```

4. After Sam picks an approach, `brainstorming` opens `shop-b1` (`Brainstorming: catalog`), writes and commits `.internal/specs/2026-12-26-catalog-design.md`, and runs the builder-check subagent. At the Spec Review gate Sam picks **Approved + stress-test**: `shop-b1` closes, `stress-test` opens `shop-s1` (`Stress-test: catalog`), interrogates 8 decision branches (pagination, image MIME limits, integer cents), edits the spec inline, and closes `shop-s1`.
5. At the Capture gate Sam saves both a decision record (`docs/decisions/integer-cents.md`, indexed by deferred knowledge-bead `shop-kb1` with `--defer 2099-01-01`) and one raw lesson via `bd remember`.

**Virtual Beads UI — after Iteration 1**
`Harness: CC` · `Branch: main` · `Workflow mode: ON` · `Skills: brainstorming -> stress-test` · `bd writes: create x6, dep add, close x2, remember`

```text
┌───────────────────────┬───────────────────────┬───────────────────────┬───────────────────────┐
│ OPEN (READY)          │ IN PROGRESS           │ BLOCKED               │ DONE                  │
├───────────────────────┼───────────────────────┼───────────────────────┼───────────────────────┤
│ shop-c1 [F] P2        │ (empty)               │ shop-c2 [F] P2        │ shop-s1 [C] P2        │
│ Cart                  │                       │ Checkout <- c1        │ Stress-test catalog   │
│                       │                       │                       │                       │
│ shop-c3 [F] P3        │                       │                       │ shop-b1 [T] P2        │
│ Admin editing         │                       │                       │ Brainstorm catalog    │
└───────────────────────┴───────────────────────┴───────────────────────┴───────────────────────┘
```

- **Epics & Dependencies:** `+ shop-c2 --blocked-by--> shop-c1` (checkout cannot enter `OPEN (READY)` until cart closes)
- **Claims, Leases, Notes & Close Reasons:**
  - `✓ shop-b1`: closed — *"Spec approved (+ stress-test) at .internal/specs/2026-12-26-catalog-design.md"*
  - `✓ shop-s1`: closed — *"Stress-test complete: 8 branches resolved, 3 spec updates, confidence: High"*
- **Persistent Memories (`bd memories`):** `+ 1 stored (0 curated -> 0 injected automatically at session start yet)`:
  - `lesson-prices-cents`: *"lesson: store all money fields as integer cents (BIGINT); convert only at display boundary"*
- **Deferred Knowledge-Beads (`kb`, hidden from board):**
  - `+ shop-kb1` (`decision`, labels `kb,pricing`, `defer_until=2099-01-01`, `metadata.doc=docs/decisions/integer-cents.md`)
- **DB Delta:** +3 open/blocked work beads, +2 closed session beads, +1 `blocks` edge, +1 deferred `kb` bead, +1 uncurated memory.

---

## Iteration 2: `writing-plans` turns the spec into a plan file

`stress-test` hands off to `writing-plans`. The agent runs its `KB check` (finds `shop-kb1` and folds integer cents into Task 1), writes `.internal/plans/2026-12-26-catalog.md` with 5 bite-sized tasks, and stops at the Plan Review and Execution Handoff gates. Sam approves and picks **Subagent-Driven**.

Notice what happens to `.beads/` here: **nothing changes yet.** `writing-plans` keeps the plan in markdown; the execution skill creates the epic and imports the child tasks only once execution begins.

**Virtual Beads UI — after Iteration 2**
`Harness: CC` · `Branch: main` · `Workflow mode: ON` · `Skills: writing-plans` · `bd writes: none (read-only KB check)`

```text
┌───────────────────────┬───────────────────────┬───────────────────────┬───────────────────────┐
│ OPEN (READY)          │ IN PROGRESS           │ BLOCKED               │ DONE                  │
├───────────────────────┼───────────────────────┼───────────────────────┼───────────────────────┤
│ shop-c1 [F] P2        │ (empty)               │ shop-c2 [F] P2        │ shop-s1 [C] P2        │
│ Cart                  │                       │ Checkout <- c1        │ Stress-test catalog   │
│                       │                       │                       │                       │
│ shop-c3 [F] P3        │                       │                       │ shop-b1 [T] P2        │
│ Admin editing         │                       │                       │ Brainstorm catalog    │
└───────────────────────┴───────────────────────┴───────────────────────┴───────────────────────┘
```

- **Epics & Dependencies:** unchanged (`shop-c2 --blocked-by--> shop-c1`)
- **Claims, Leases, Notes & Close Reasons:** unchanged
- **Persistent Memories (`bd memories`):** unchanged (1 uncurated)
- **Deferred Knowledge-Beads (`kb`):** `shop-kb1` read during `KB check` (`1 bead hit, 1 read — folded into Task 1`)
- **DB Delta:** 0 writes — `.internal/plans/2026-12-26-catalog.md` is now on disk; task beads appear in Iteration 3.

---

## Iteration 3: `subagent-driven-development` imports the epic graph and dispatches a parallel batch

The Claude Code session becomes a coordinator. It creates `Epic: catalog` (`shop-e1`), bulk-imports 5 child tasks via `bd import -`, wires ordering via `bd batch`, links `shop-e1` back to `shop-b1` with `discovered-from`, and creates `.worktrees/catalog` via `bd worktree create`:

```bash
bd create "Epic: catalog" -t epic -p 2 -d "Plan: .internal/plans/2026-12-26-catalog.md
Spec: .internal/specs/2026-12-26-catalog-design.md
## Success Criteria
- Product CRUD, image uploads, paginated listing, detail page, and search index pass tests"   # -> shop-e1
bd import - < catalog-tasks.jsonl                                                            # -> shop-e1.1 .. shop-e1.5
printf 'dep add shop-e1.3 shop-e1.1 blocks\ndep add shop-e1.4 shop-e1.1 blocks\ndep add shop-e1.4 shop-e1.2 blocks\ndep add shop-e1.5 shop-e1.3 blocks\ndep add shop-e1.5 shop-e1.4 blocks\n' | bd batch
bd dep add shop-e1 shop-b1 --type discovered-from
bd worktree create .worktrees/catalog --branch feat/catalog
```

When the coordinator runs `bd ready --parent shop-e1`, two tasks come back unblocked (`shop-e1.1` and `shop-e1.2`). Because `>= 2` tasks are ready, SDD enters **Parallel Batch Mode**: it claims `shop-e1`, `shop-e1.1`, and `shop-e1.2`, pushes the claim with `bd dolt push`, creates two isolated task worktrees (`.worktrees/catalog-t1`, `.worktrees/catalog-t2`), writes their brief files under `.internal/sdd/`, and dispatches two fresh implementer subagents side by side. Neither subagent ever runs `bd`.

**Virtual Beads UI — after Iteration 3**
`Harness: CC (coordinator + 2 implementers)` · `Worktrees: .worktrees/catalog, -t1, -t2` · `Skills: SDD + using-git-worktrees + TDD` · `bd writes: create epic, import 5 tasks, batch 5 blocks, dep add, claim x3, dolt push`

```text
┌───────────────────────┬───────────────────────┬───────────────────────┬───────────────────────┐
│ OPEN (READY)          │ IN PROGRESS           │ BLOCKED               │ DONE                  │
├───────────────────────┼───────────────────────┼───────────────────────┼───────────────────────┤
│ shop-c1 [F] P2        │ shop-e1 [E] P2        │ shop-e1.3 [T] P2      │ shop-s1 [C] P2        │
│ Cart                  │ Epic: catalog (CC)    │ List API    <- e1.1   │ Stress-test catalog   │
│                       │                       │                       │                       │
│ shop-c3 [F] P3        │ shop-e1.1 [T] P2      │ shop-e1.4 [T] P2      │ shop-b1 [T] P2        │
│ Admin editing         │ Product model CC ~4m  │ Detail page <- .1,.2  │ Brainstorm catalog    │
│                       │                       │                       │                       │
│                       │ shop-e1.2 [T] P2      │ shop-e1.5 [T] P2      │                       │
│                       │ Image store   CC ~4m  │ Search idx  <- .3,.4  │                       │
│                       │                       │                       │                       │
│                       │                       │ shop-c2 [F] P2        │                       │
│                       │                       │ Checkout    <- c1     │                       │
└───────────────────────┴───────────────────────┴───────────────────────┴───────────────────────┘
```

- **Epics & Dependencies:**
  - `+ shop-e1 (Epic: catalog)` `--discovered-from--> shop-b1` with 5 `parent-child` children (`shop-e1.1..e1.5`)
  - `+ blocked by`: `e1.3 <- e1.1`; `e1.4 <- e1.1, e1.2`; `e1.5 <- e1.3, e1.4`
- **Claims, Leases, Notes & Close Reasons:**
  - `+ shop-e1`, `+ shop-e1.1`, `+ shop-e1.2`: claimed by Sam (`CC`), local leases `expires in 4m` (refreshed via `bd heartbeat` on every subagent return)
- **Persistent Memories (`bd memories`):** 1 uncurated (`lesson-prices-cents`)
- **Deferred Knowledge-Beads (`kb`):** `shop-kb1` (`integer-cents.md`)
- **DB Delta:** +1 epic, +5 child tasks, +11 edges (5 `parent-child`, 5 `blocks`, 1 `discovered-from`), 3 active claims pushed to remote.

---

## Iteration 4: task review, Fix Round 1, deferred minor, and automatic unblocking

Both implementers commit inside their task worktrees and write their report files. The coordinator generates two review diff packages and dispatches a fresh Task Reviewer for each:

1. **`shop-e1.1` (Product model):** Reviewer returns **Spec compliant + Approved**. Coordinator merges `feature/catalog/e1.1` into `feat/catalog`, runs the full test suite in `.worktrees/catalog` (green), removes `.worktrees/catalog-t1`, and closes `shop-e1.1`.
2. **`shop-e1.2` (Image store):** Reviewer returns **Needs fixes** — 1 **Important** finding (missing MIME magic-byte validation on uploaded files) and 1 **Minor** finding (`MAX_UPLOAD_MB` hardcoded inline).
   - Coordinator dispatches a **fresh implementer** (Fix Round 1 of 5) with the task brief and the Important finding, then a scoped **Re-Reviewer** against the fix diff (`ROUND0_HEAD..HEAD`) plus the coordinator's green test-suite run → **PASS**.
   - Coordinator merges `feature/catalog/e1.2` into `feat/catalog`, removes `.worktrees/catalog-t2`, ledgers the unfixed Minor on the epic (`bd note shop-e1 "Task 2: minor (deferred): extract MAX_UPLOAD_MB constant"`), and closes `shop-e1.2`.

Because both `shop-e1.1` and `shop-e1.2` are now closed, `bd ready --parent shop-e1` **automatically promotes `shop-e1.3` and `shop-e1.4` from `BLOCKED` to `OPEN (READY)`** without any manual status updates.

**Virtual Beads UI — after Iteration 4**
`Harness: CC (coordinator + reviewers + fix round 1)` · `Worktree: .worktrees/catalog` · `Skills: SDD + requesting-code-review + verification-before-completion` · `bd writes: heartbeat, note x1, close x2, worktree remove x2, dolt push`

```text
┌───────────────────────┬───────────────────────┬───────────────────────┬───────────────────────┐
│ OPEN (READY)          │ IN PROGRESS           │ BLOCKED               │ DONE                  │
├───────────────────────┼───────────────────────┼───────────────────────┼───────────────────────┤
│ shop-e1.3 [T] P2      │ shop-e1 [E] P2        │ shop-e1.5 [T] P2      │ shop-e1.2 [T] P2      │
│ List API (unblocked)  │ Epic: catalog (CC)    │ Search idx  <- .3,.4  │ Image store (fix r1)  │
│                       │                       │                       │                       │
│ shop-e1.4 [T] P2      │                       │ shop-c2 [F] P2        │ shop-e1.1 [T] P2      │
│ Detail page (ready)   │                       │ Checkout    <- c1     │ Product model         │
│                       │                       │                       │                       │
│ shop-c1 [F] P2        │                       │                       │ (+2 earlier done)     │
│ Cart                  │                       │                       │                       │
│                       │                       │                       │                       │
│ shop-c3 [F] P3        │                       │                       │                       │
│ Admin editing         │                       │                       │                       │
└───────────────────────┴───────────────────────┴───────────────────────┴───────────────────────┘
```

- **Epics & Dependencies:** `~ shop-e1` now has 2/5 tasks closed; closing `e1.1` + `e1.2` satisfied every blocker on `e1.3` and `e1.4`.
- **Claims, Leases, Notes & Close Reasons:**
  - `✓ shop-e1.1`: closed — *"Completed: commits 3f2a1b0..9c8d7e6, 14/14 tests green, review clean"*
  - `✓ shop-e1.2`: closed — *"Completed: commits 4a19c0e..8d22f11, fix round 1 (MIME check) re-review PASS, 22/22 tests green"*
  - `~ shop-e1` notes: `+ Task 2: minor (deferred): extract MAX_UPLOAD_MB constant`
- **Persistent Memories (`bd memories`):** 1 uncurated (`lesson-prices-cents`)
- **Deferred Knowledge-Beads (`kb`):** `shop-kb1` (`integer-cents.md`)
- **DB Delta:** 2 tasks closed with commit ranges, 1 deferred minor ledgered on epic, 2 downstream tasks automatically unblocked.

---

## Iteration 5: concurrent cross-harness design in Codex (`getting-up-to-speed` → `brainstorming`)

Claude Code claims `shop-e1.3` and `shop-e1.4` and keeps building inside `.worktrees/catalog`. While it runs, Sam opens **Codex** in the main checkout (`.beads-workflow` is `on`, so Codex loads the full workflow too):

> Where are we?

`getting-up-to-speed` runs `orient.sh` (read-only) and shows `shop-e1`, `shop-e1.3`, and `shop-e1.4` in progress under Claude Code, plus `shop-c1` (`Cart`) and `shop-c3` (`Admin`) ready. It claims nothing.

> $brainstorming Let's design the cart. Work on shop-c1.

Codex runs its `KB check`, reads `shop-kb1` (`integer-cents.md`), and designs cart totals in integer cents without asking Sam to repeat the earlier decision. Codex opens `shop-b2` (`Brainstorming: cart`), writes `.internal/specs/2026-12-26-cart-design.md` and `.internal/plans/2026-12-26-cart.md`, attaches the spec and plan paths to `shop-c1` via `bd note`, and closes `shop-b2`. Sam pauses before building cart because catalog is still touching shared files.

**Virtual Beads UI — after Iteration 5**
`Harnesses: CC (.worktrees/catalog) + CX (main)` · `Workflow mode: ON` · `Skills: CX getting-up-to-speed -> brainstorming -> writing-plans` · `bd writes: CC claim x2; CX create/close shop-b2, note shop-c1`

```text
┌───────────────────────┬───────────────────────┬───────────────────────┬───────────────────────┐
│ OPEN (READY)          │ IN PROGRESS           │ BLOCKED               │ DONE                  │
├───────────────────────┼───────────────────────┼───────────────────────┼───────────────────────┤
│ shop-c1 [F] P2        │ shop-e1 [E] P2        │ shop-e1.5 [T] P2      │ shop-b2 [T] P2        │
│ Cart (spec+plan ok)   │ Epic: catalog (CC)    │ Search idx  <- .3,.4  │ Brainstorm cart (CX)  │
│                       │                       │                       │                       │
│ shop-c3 [F] P3        │ shop-e1.3 [T] P2      │ shop-c2 [F] P2        │ shop-e1.2 [T] P2      │
│ Admin editing         │ List API      CC ~4m  │ Checkout    <- c1     │ Image store (fix r1)  │
│                       │                       │                       │                       │
│                       │ shop-e1.4 [T] P2      │                       │ (+3 earlier done)     │
│                       │ Detail page   CC ~4m  │                       │                       │
└───────────────────────┴───────────────────────┴───────────────────────┴───────────────────────┘
```

- **Epics & Dependencies:** unchanged (`shop-e1` 2/5 closed; `shop-c2 --blocked-by--> shop-c1`)
- **Claims, Leases, Notes & Close Reasons:**
  - `~ shop-e1.3`, `~ shop-e1.4`: claimed by `CC` (`~4m` leases)
  - `✓ shop-b2`: closed by `CX` — *"Spec and plan approved at .internal/plans/2026-12-26-cart.md"*
  - `~ shop-c1` notes: `+ Spec: .internal/specs/2026-12-26-cart-design.md; Plan: .internal/plans/2026-12-26-cart.md`
- **Persistent Memories (`bd memories`):** 1 uncurated (`lesson-prices-cents`)
- **Deferred Knowledge-Beads (`kb`):** `shop-kb1` (`integer-cents.md`) — read by Codex across harnesses
- **DB Delta:** +1 closed design bead (`shop-b2`), +1 note on `shop-c1`, 2 new active claims in `CC`, zero file collision with `.worktrees/catalog`.

---

## Iteration 6: concurrent bugfix in Antigravity (`systematic-debugging` + TDD)

While spot-checking the shared formatting helper on `main`, Sam notices prices printing as `12.500` instead of `12.50`. Sam opens **Antigravity**:

> Fix this bug: product prices render as 12.500 instead of 12.50. Use a separate worktree.

Three harnesses now coordinate on one shared `.beads/` database without stepping on each other: `CC` finishes `e1.3` + `e1.4` and claims `e1.5` in `.worktrees/catalog`; `CX` is idle; `AG` creates `shop-g1 [B] P1`, claims it, and creates `.worktrees/fix-price` via `bd worktree create`.

`systematic-debugging` isolates the root cause (a locale-dependent formatter using 3 fractional digits), `test-driven-development` adds a failing regression test first and fixes it, and at `finishing-a-development-branch` Sam picks **Merge locally** — pulling `main`, merging `fix-price`, re-running tests on `main`, pushing, removing `.worktrees/fix-price`, and closing `shop-g1`. At the Capture gate Sam saves a second raw lesson memory.

**Virtual Beads UI — after Iteration 6**
`Harnesses: CC (.worktrees/catalog) + AG (.worktrees/fix-price -> main)` · `Skills: AG systematic-debugging -> TDD -> finishing-a-development-branch` · `bd writes: CC close e1.3/e1.4, claim e1.5; AG create/claim/close shop-g1, remember, dolt push`

```text
┌───────────────────────┬───────────────────────┬───────────────────────┬───────────────────────┐
│ OPEN (READY)          │ IN PROGRESS           │ BLOCKED               │ DONE                  │
├───────────────────────┼───────────────────────┼───────────────────────┼───────────────────────┤
│ shop-c1 [F] P2        │ shop-e1 [E] P2        │ shop-c2 [F] P2        │ shop-g1 [B] P1        │
│ Cart (spec+plan ok)   │ Epic: catalog (CC)    │ Checkout    <- c1     │ Price decimals (AG)   │
│                       │                       │                       │                       │
│ shop-c3 [F] P3        │ shop-e1.5 [T] P2      │                       │ shop-e1.4 [T] P2      │
│ Admin editing         │ Search idx    CC ~4m  │                       │ Detail page           │
│                       │                       │                       │                       │
│                       │                       │                       │ (+6 earlier done)     │
└───────────────────────┴───────────────────────┴───────────────────────┴───────────────────────┘
```

- **Epics & Dependencies:** `~ shop-e1` now has 4/5 tasks closed (`e1.3`, `e1.4` done; `e1.5` unblocked and claimed by `CC`)
- **Claims, Leases, Notes & Close Reasons:**
  - `✓ shop-g1` (`bug`, P1): closed by `AG` — *"Merged fix-price to main (c18b4a2), price-format regression test 1/1 + suite 31/31 green"*
  - `~ shop-e1.5`: claimed by `CC` (`~4m` lease)
- **Persistent Memories (`bd memories`):** `+ 2 stored (0 curated -> still 0 injected automatically at session start)`:
  - `lesson-prices-cents`: *"lesson: store all money fields as integer cents (BIGINT); convert only at display boundary"*
  - `+ lesson-currency-format-locale`: *"lesson: pass explicit minimumFractionDigits:2, maximumFractionDigits:2 to Intl.NumberFormat; never rely on host locale default"*
- **Deferred Knowledge-Beads (`kb`):** `shop-kb1` (`integer-cents.md`)
- **DB Delta:** +1 P1 bug filed and closed with merged commit SHA, +2 catalog tasks closed, +1 raw lesson memory saved.

---

## Iteration 7: cross-harness review, `document-release`, finish, and `memory-curator`

`shop-e1.5` finishes and passes task review. Before integrating `feat/catalog`, Sam asks **Codex** for a cross-vendor second opinion:

> Review branch feat/catalog against .internal/specs/2026-12-26-catalog-design.md. Do not change anything.

Codex flags one Important defect: the list query runs unbounded when `page` is omitted. Sam pastes the finding into Claude Code; `receiving-code-review` verifies it against the code, adds a failing test, and fixes it. Sam then says `"Finish the branch"` in Claude Code:

1. `document-release` opens `shop-d1` (`Docs: update README for catalog`), syncs `README.md` in its own `docs:` commit, and closes `shop-d1`.
2. `finishing-a-development-branch` presents its integration menu; Sam picks **Merge locally**. It pulls `main` (picking up Antigravity's `fix-price` commit), merges `feat/catalog`, re-runs the full test suite on merged `main`, removes `.worktrees/catalog --merged-into main`, runs `bd epic close-eligible` (automatically closing `shop-e1` once all 5 children are closed), and pushes both Dolt and git.
3. Sam invokes `/beads-superpowers:memory-curator` before ending the day. The curator proposes its exact commands, Sam approves, and both raw lessons are enriched with `@type` and `@salience=5` headers.

**Virtual Beads UI — after Iteration 7**
`Harnesses: CX (review) + CC (merge + docs + curate)` · `Branch: main` · `Skills: receiving-code-review -> document-release -> finishing-a-development-branch -> memory-curator` · `bd writes: close e1.5, create/close d1, epic close-eligible, remember --key (curated), dolt push`

```text
┌───────────────────────┬───────────────────────┬───────────────────────┬───────────────────────┐
│ OPEN (READY)          │ IN PROGRESS           │ BLOCKED               │ DONE                  │
├───────────────────────┼───────────────────────┼───────────────────────┼───────────────────────┤
│ shop-c1 [F] P2        │ (empty)               │ shop-c2 [F] P2        │ shop-e1 [E] P2        │
│ Cart (spec+plan ok)   │                       │ Checkout    <- c1     │ Epic: catalog         │
│                       │                       │                       │                       │
│ shop-c3 [F] P3        │                       │                       │ shop-d1 [C] P2        │
│ Admin editing         │                       │                       │ Docs: catalog README  │
│                       │                       │                       │                       │
│                       │                       │                       │ shop-e1.5 [T] P2      │
│                       │                       │                       │ Search idx            │
│                       │                       │                       │                       │
│                       │                       │                       │ (+8 earlier done)     │
└───────────────────────┴───────────────────────┴───────────────────────┴───────────────────────┘
```

- **Epics & Dependencies:** `✓ shop-e1` closed automatically by `bd epic close-eligible` ("All children completed")
- **Claims, Leases, Notes & Close Reasons:**
  - `✓ shop-e1.5`: closed — *"Completed: commits 91b3e0a..d77c201 + Codex unbounded-page fix, 44/44 tests green"*
  - `✓ shop-d1`: closed — *"Docs audit: updated README.md catalog endpoints (commit 2a91f4c)"*
  - `shop-e1` preserved notes: *"Task 2: minor (deferred): extract MAX_UPLOAD_MB constant"* (still auditable via `bd show shop-e1`)
- **Persistent Memories (`bd memories`) — Before vs. After `memory-curator`:**
  - **Before:** `2 memories stored, none curated yet` (0 injected automatically at session start; agent had to search manually)
  - **After (`✓` curated):** `2 of 2 core memories injected automatically on every workflow-on session start`:
    - `✓ lesson-prices-cents`: `@type=semantic:lesson @created=2026-12-26 @salience=5 Store all money fields as integer cents (BIGINT); convert only at display boundary.`
    - `✓ lesson-currency-format-locale`: `@type=semantic:lesson @created=2026-12-26 @salience=5 Always pass explicit minimumFractionDigits:2, maximumFractionDigits:2 to Intl.NumberFormat.`
- **Deferred Knowledge-Beads (`kb`):** `shop-kb1` (`integer-cents.md`)
- **DB Delta:** Epic closed (`shop-e1`), docs chore closed (`shop-d1`), both raw memories promoted to salience-5 ambient core memories, everything pushed via `bd dolt push && git push`.

---

## Iteration 8: mid-build `session-handoff` in Codex and next-day resume in Claude Code

The next morning, Sam opens **Codex** to build the cart (`shop-c1`) from its approved plan. Codex creates `Epic: cart` (`shop-e2`, 3 tasks `shop-e2.1..e2.3` in `.worktrees/cart`), finishes `shop-e2.1`, and commits a failing TDD test partway through `shop-e2.2` when Sam has to step away.

Sam explicitly invokes `$session-handoff` (`session-handoff` is human-invoked only). It writes `.internal/handoff/2026-12-27-cart-handoff.md` (with `@ <HEAD-sha>` on its branch line and zero secrets) and stores a `continuation-2026-12-27-cart` memory, then Sam closes out with `bd dolt push` and `git push`.

That afternoon, Sam opens **Claude Code** instead of Codex:

1. `hooks/session-start` sees `.beads-workflow` = `on` and automatically injects **both** salience-5 lessons **and** `continuation-2026-12-27-cart` inside `<beads-context>`.
2. Sam says `"Where are we?"`. `getting-up-to-speed` cross-checks the handoff's `@ <sha>` against `HEAD` (`✓ fresh`), greets Sam with *"Welcome back — last thread was cart totals rounding test in `shop-e2.2`"*, archives `.internal/handoff/2026-12-27-cart-handoff.md` into `.internal/handoff/archive/`, and stops for Sam's call.
3. Sam says `"Continue the plan for shop-e2"`. Claude Code finishes `shop-e2.2` and `shop-e2.3` inside `.worktrees/cart`, integrates `feat/cart` into `main`, closes `shop-e2` and `shop-c1`, and lands the plane. Closing `shop-c1` **automatically unblocks `shop-c2` (`Feature: checkout`) into `OPEN (READY)`**.

**Virtual Beads UI — after Iteration 8 (end of cart, checkout unblocked)**
`Harness: CX (handoff) -> CC (resume & finish)` · `Branch: main` · `Skills: session-handoff -> getting-up-to-speed -> SDD -> finishing-a-development-branch` · `bd writes: close e2.1..e2.3, epic close-eligible, close c1, forget stale continuation, dolt push`

```text
┌───────────────────────┬───────────────────────┬───────────────────────┬───────────────────────┐
│ OPEN (READY)          │ IN PROGRESS           │ BLOCKED               │ DONE                  │
├───────────────────────┼───────────────────────┼───────────────────────┼───────────────────────┤
│ shop-c2 [F] P2        │ (empty)               │ (empty)               │ shop-e2 [E] P2        │
│ Checkout (unblocked)  │                       │                       │ Epic: cart (CX->CC)   │
│                       │                       │                       │                       │
│ shop-c3 [F] P3        │                       │                       │ shop-c1 [F] P2        │
│ Admin editing         │                       │                       │ Cart                  │
│                       │                       │                       │                       │
│                       │                       │                       │ shop-e2.3 [T] P2      │
│                       │                       │                       │ Cart UI + totals      │
│                       │                       │                       │                       │
│                       │                       │                       │ (+13 earlier done)    │
└───────────────────────┴───────────────────────┴───────────────────────┴───────────────────────┘
```

- **Epics & Dependencies:** `✓ shop-e2` (`Epic: cart`, 3/3 children closed) and `✓ shop-c1` closed → `shop-c2` (`Feature: checkout`) is now unblocked in `OPEN (READY)`.
- **Claims, Leases, Notes & Close Reasons:**
  - `✓ shop-e2`: closed ("All children completed"; merged `feat/cart` to `main`, 63/63 tests green)
  - `✓ shop-c1`: closed ("Delivered by epic shop-e2")
- **Persistent Memories (`bd memories`):** 2 curated core memories active (`lesson-prices-cents`, `lesson-currency-format-locale`); `continuation-2026-12-27-cart` consumed and handoff file moved to `.internal/handoff/archive/`.
- **Deferred Knowledge-Beads (`kb`):** `shop-kb1` (`integer-cents.md`) still available for checkout's `KB check`.
- **DB Delta:** Cross-harness handoff consumed and archived, cart epic and feature closed, checkout unblocked, `bd dolt push && git push` clean.

## What kept it under control

- **Casual by default, formal on demand.** Iteration 0 stayed completely out of `.beads/` because workflow mode starts `off`; formal tracking started only when Sam said `"workflow on"`.
- **One source of truth across three harnesses.** Claude Code, Codex, and Antigravity shared no chat history - they coordinated through claims, dependency edges, notes, curated memories, deferred `kb` beads, and handoff files.
- **Dependencies drive sequencing automatically.** Closing `e1.1` + `e1.2` unlocked `e1.3` + `e1.4`; closing `shop-c1` unlocked `shop-c2` (`Checkout`) without anyone dragging cards by hand.
- **Every session holds a different bead in its own worktree, and merges stay serial.** Antigravity shipped a P1 fix to `main` while Claude Code built catalog in `.worktrees/catalog` and Codex designed cart on `main`; each branch integrated one at a time with tests re-run on the merged result.
- **Curated memories and deferred `kb` beads outlive conversations.** Decisions made on Day 1 in Claude Code informed Codex later that day and Claude Code on Day 2 - without repeating context or storing secrets.
