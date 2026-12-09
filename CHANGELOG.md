# Changelog

## 2.1.0 — 2026-12-08

**Leaner AGENTS.md, plus checks that run.** Everyday rules stay inline; rarely triggered ones load on demand; formats and caps get a checker instead of a request.

- **AGENTS.md: 2,829 → 1,621 words.** Eight blocks rewritten shorter (`@2.1.0`); `plain-language` and `grounding-protocol` unchanged (`@1.11.0`). The worklog and decision formats, focus rule, memory rules and close checklist stay inline because every session uses them.
- **New framework-owned files (strategy `framework-owned`, replaced on update):** `proto/rules/` (`mirrors.md`, `connections.md`, `milestones.md`, `caps.md`, `map.md`), read when the orient block's trigger table says so; `proto/bin/start` (the session-start read; notes the session's starting commit), `proto/bin/check` (worklog and decision formats, tags, DEC numbering and order, memory index and fact files, all caps), `proto/bin/close` (what the session still owes, judged against its starting commit); `proto/hooks/pre-commit`.
- **Opt-ins (manifest `opt_ins`, asked at init; on only with the owner's yes; proto-init suggests yes for `commit-check`, no for `claude-hooks`):** `commit-check` sets `core.hooksPath proto/hooks`, so commits touching `proto/` must pass `proto/bin/check --staged` (only entries added in that commit are format-checked). `claude-hooks` merges `.claude/settings.json`: SessionStart runs `proto/bin/start --hook` (also after compaction), Stop runs `proto/bin/close --hook`, which sends Claude back once to fix what is missing.
- **Blocks removed (tombstoned):** `mirrors-lifecycle` and `connections-protocol`, now `proto/rules/mirrors.md` and `proto/rules/connections.md`. **New block `externals-protocol`** keeps a short inline version of both (where mirrors and connections live, "edited, NOT deployed", credentials by location only): in the benchmark, Haiku 4.5 without it saved an external template outside `proto/mirrors/` in 6 of 6 runs. Blocks: 12 → 11.
- `proto/bin/check` also refuses a commit that changes or removes a past worklog or decision heading, unless rotation moved it unchanged into `proto/archives/` (benchmark: Sonnet once cut the date off an old heading while inserting a new entry, and the format check alone missed it).
- `tests/check.sh` covers the scripts and the hook (run under dash and bash).
- proto-init: copies framework-owned files, asks the opt-ins, runs the check before its commit. proto-update: replaces framework-owned files, offers opt-ins never asked, reports check problems without editing data.

## 2.0.0 — 2026-09-30

**MAJOR: AGENTS.md is now the canonical protocol file; CLAUDE.md is the import shim.** The 1.12.0 arrangement was inverted: OpenCode reads AGENTS.md but does not expand `@` imports, so the old `@CLAUDE.md` shim left OpenCode sessions protocol-less. Claude Code *does* expand imports in CLAUDE.md — so the one harness that can follow a pointer now gets the pointer, and every AGENTS.md-native harness (OpenCode, Goose, Codex, …) gets the real file.

- `core/AGENTS.md` = the full protocol (all 12 blocks + non-block sections), strategy `merge-blocks`.
- `core/CLAUDE.md` = two-line shim with `@AGENTS.md`, new strategy `ensure-import` (exists → append the import line if missing, touch nothing else).
- Data-file pointer headers now point at AGENTS.md. `change-discipline` →2.0.0 (root layout + swapped file roles).
- proto-init: blocks merge into AGENTS.md; scan's "Working on the code" section lands there; an existing content-bearing CLAUDE.md is flagged with the suggestion to move its content into AGENTS.md.
- proto-update: targets AGENTS.md.

**Migration 1.x → 2.0.0 (proto-update walks this with the owner):**
1. Move the ENTIRE content of the project's CLAUDE.md into AGENTS.md. If a 1.12.0-era AGENTS.md shim exists, replace it with this content; if the project has its own AGENTS.md content, keep it above the moved-in protocol.
2. Replace CLAUDE.md's content with the shim: a title line plus `@AGENTS.md`.
3. With the owner's OK, update the pointer line in `proto/` data-file headers from CLAUDE.md to AGENTS.md (data files — flag if declined).
4. Proceed with normal block swaps in AGENTS.md; stamp `proto/VERSION` 2.0.0.


## 1.12.0 — 2026-09-18

Goose (and any other harness that reads `AGENTS.md`) now works on a fresh proto project with no manual step — the template ships the shim.

- **New core file: `core/AGENTS.md` → project-root `AGENTS.md`, strategy `copy-if-absent`.** It holds the relative import `@CLAUDE.md` plus a short operational note, so an `AGENTS.md`-reading harness loads the project's CLAUDE.md (all protocol blocks) into context. Project-specific rules — run from the repo root, local-only git, destructive-command go-ahead, sub-agents skip protocols, owner decides — stay in CLAUDE.md, set by proto-init from the onboarding answers; the shim duplicates none of it.
- **An existing `AGENTS.md` is never overwritten** — `copy-if-absent` skips the collision and reports it, so a project with its own shim (e.g. one hand-made before this release) keeps it untouched.
- **`change-discipline` block bumped to 1.9.0** — it said "Only CLAUDE.md lives at the root", now false: the root layout line names both `CLAUDE.md` and `AGENTS.md`, and the map table gains an `AGENTS.md` row.
- Blocks: 12 (unchanged in count; `change-discipline` swapped 1.8.0 → 1.9.0).


## 1.11.0 — 2026-09-10

Two new framework-owned behavior blocks — baked in so every agent on a proto project follows them regardless of its own memory or configuration:

- **`plain-language`** — everything the owner reads is in the owner's working language (new `{{OWNER_LANGUAGE}}` placeholder, init question, default English), plain full sentences, no jargon. Questions get direct answers under 50 words with no unsolicited explanations; every answer to a question carries a confidence percentage tied to how grounded it is (below 80% → one line naming what would confirm it). Foreign-language quotes always shown with a translation; one action per list item; contradictions reported as expected / found / clash / who acts.
- **`grounding-protocol`** — every claim and action grounded in a named source; assumptions flagged as "assumption: X — confirm?" and stopped on, never defaulted; agreeing with the owner is not a goal — ungrounded or breaking requests get pushback (disagreement first, grounded reasons, grounded alternatives); source conflicts written into the record and raised, never silently resolved; negative search results reported as "not found in <scope>", never "does not exist".
- Blocks: 10 → 12.


## 1.10.0 — 2026-08-25

Orient rewritten as a read ladder (`orient` →1.10.0) — cheaper, more deterministic, and sub-agent/concurrency aware.

- **Session start is one bounded command** (verbatim in the block): STATE + memory index whole, worklog top entry via `head -20`, context stamps via `head -4`. Every limit is guaranteed by an existing protocol cap; a visibly truncated top entry (no **Commits:** line) → read the file. Replaces 4-6 full-file reads whose "skim" instruction was not executable as written.
- **Escalation is trigger-based, not size-based:** modify/answer-from-state → Open state + mirror register; resuming a workstream → tag-grep then full entries; relevant snapshot/fact → full read; deeper background → connections. Full reads are the ladder's upper rungs, never forbidden — just never paid for before a trigger says they're needed.
- **Sub-agent rule:** dispatched sub-agents skip all protocols — task from prompt, report back, never write `proto/` or commit; the dispatching session is the sole scribe.
- **Concurrency rule:** one writing session per working tree; a second concurrent session stays read-only or uses its own git worktree.
- `worklog-protocol` (→1.10.0) and `memory-protocol` (→1.10.0): session-start read rules now defer to the ladder instead of restating it.


## 1.9.1 — 2026-08-21

proto-update hardened by a live run against a real 1.6.0-era project:

- Preflight accepts the legacy root `PROTO_VERSION` stamp (older installs) instead of aborting as "not initialized"; apply migrates the stamp to `proto/VERSION` and deletes the root file.
- Report now flags — never touches — legacy leftovers outside the markers: non-block sections superseded by blocks, and old-style data-file headers still carrying protocol text, each with its suggested manual cleanup.


## 1.9.0 — 2026-08-21

- **New skill: proto-update.** Brings an initialized project's blocks up to the template: plan (swap outdated / add missing + dependent sections / remove tombstoned / skip current-or-ahead) → owner confirms → apply marker-to-marker → stamp `proto/VERSION` → commit + per-block report. Stops at MAJOR boundaries and walks the CHANGELOG migration list with the owner; never downgrades; never touches anything outside block markers or any `proto/` data file.
- proto-init's already-initialized abort now points to proto-update.


## 1.8.0 — 2026-08-21

Updatability foundations: one home for protocol text, framework-owned blocks, tombstones, update policy.

- **All protocol text now lives in CLAUDE.md blocks — data files carry a one-line pointer.** New `decisions-protocol` block (numbering, freeze rules, entry format, rotation) and `connections-protocol` block (Mechanism values, Verified rule, credential locations); `ideas-protocol` (→1.8.0) absorbed the entry format. decisions.md, IDEAS.md, WORKLOG.md, STATE.md, connections.md headers slimmed to pointers — a block update can no longer contradict a frozen file header.
- **Ownership rule** in the map block (→1.8.0): proto blocks are framework-owned — never edit inside the markers; customizations live outside, and outside text wins on conflict.
- **Block tombstones**: `manifest.json` → `removed_blocks` records every deleted block (starting with `external-conventions`, removed in 1.7.0) so proto-update can clean them up across skipped versions.
- **Update policy** in the README: MINOR/PATCH = block swaps and additive changes only; file moves/renames/deletes = MAJOR with a written migration list; data files and module files are never updated in place.
- Blocks: 8 → 10.


## 1.7.1 — 2026-08-21

- proto-init template source is no longer a hardcoded personal path: `PROTO_TEMPLATE_PATH` env var → local checkout; otherwise clone the public repo (https://github.com/AGTGreg/ProtoFramework); otherwise ask. Closes the last machine-specific detail (audit finding N1) — the skill now works on any machine.


## 1.7.0 — 2026-07-24

Simplification pass on the protocol surface (audit findings N2-N5).

- Merged "Where things live" into the `change-discipline` block (→1.7.0) — now one version-managed map: Path | Holds | How it changes. Three overlapping descriptions of the filesystem became one.
- Removed the vestigial `external-conventions` block (blocks 9 → 8) — its principle line ("pointers, never copies") folded into the "Convention pointers" section header.
- Session-close checklist regrouped 9 → 5 items (→1.7.0), no content dropped: worklog+Focus, STATE, record-kept (decisions/ideas/memory), externals-flagged (mirrors/context), committed.
- Worklog tags rule no longer assumes a task tracker exists (`worklog-protocol` →1.7.0).


## 1.6.0 — 2026-07-17

- `orient` (→1.6.0): context snapshots are skimmed, not read — title + snapshot stamp per file at session start; full read only when a file bears on the current task. Mirrors the memory-index pattern; keeps orient cost flat as `proto/context/` grows. Stale/contradicted stamps still trigger a refresh of that file.

## 1.5.0 — 2026-07-17

Determinism audit: ambiguities and contradictions in the agent-facing protocol text resolved.

- **Project data moved out of versioned blocks** — `{{WORKLOG_TAGS}}` and `{{CONVENTION_POINTERS}}` now live in dedicated non-block sections ("Worklog tags", "Convention pointers") that proto-update never touches; the blocks reference them by name. Fixes future block updates clobbering project data.
- memory-protocol: qualification test now points to "the knowledge sources in `proto/connections.md`" instead of a leftover "the wiki".
- Focus rule de-circularized: a direct owner instruction is its own authorization (state milestone impact in one line, proceed); the challenge-and-park step applies to agent-proposed work.
- Stage transitions are proposals: all milestone items checked → agent drafts next Milestone + IDEAS sweep (promote/reject per idea), owner confirms, then STATE updates. Same authority rule added to the ideas sweep.
- Worklog entry format gains an optional `**Focus:**` line — required exactly when a session didn't advance the Milestone; checklist references it. `grep "Focus:"` doubles as a drift report.
- CLAUDE.md rules-only rule got its exemption defined: build/test/run commands ARE rules of operation; stack detail/layout/services go to `proto/context/architecture.md` only (scan step aligned).
- decisions.md flipped to newest-first under the `---` marker — same order as the worklog; rotation cuts from the bottom.
- Worklog timestamps declared local time; "owner" defined ("the human running this project"); merge-blocks now also appends the non-block sections blocks depend on.
- Blocks bumped to 1.5.0: state-protocol, ideas-protocol, worklog-protocol, memory-protocol, session-close-checklist, change-discipline, external-conventions. Unchanged: orient, mirrors-lifecycle (1.4.0).

## 1.4.0 — 2026-07-17

Namespaced installation: everything lands inside `proto/`.

- All proto files in target projects now live under a single `proto/` directory — STATE, IDEAS, WORKLOG, decisions, connections, memory/, context/, docs/, archives/, on-demand mirrors/, and the version stamp (now `proto/VERSION`). Only CLAUDE.md stays at the repo root, for its auto-load contract.
- Why: the project's own files own the root; one namespaced dir keeps the operational record visually separate and eliminates collisions with common project dir names (`docs/`, `context/`, `memory/`, `archives/`).
- All blocks except `external-conventions` bumped to 1.4.0 (path references); grep/rotation commands are repo-root-relative under `proto/`.
- proto-init: preflight checks `proto/VERSION`; scan writes to `proto/context/architecture.md`; merge report suggests `proto/…` homes.

## 1.3.0 — 2026-07-17

Focus discipline: milestones, an idea parking lot, and a lean-CLAUDE.md guard.

- STATE.md gains a **Milestone** section — the current stage's finish line as 3-7 must-land checkable items, nothing optional. All checked → stage advances, next milestone written, IDEAS.md swept. (`state-protocol` →1.3.0.)
- **Focus rule**: every task is checked against the Milestone before starting; non-advancing work is called out and proposed for parking — proceeding needs the owner's explicit "do it anyway".
- New core `IDEAS.md` + `ideas-protocol` block — cheap mid-session parking for out-of-scope ideas (2-4 lines each); curated, not append-only: every entry is eventually promoted into the Milestone/tracker or deleted; swept at milestone completion, not read every session.
- Session-close checklist (→1.3.0): "did this session advance the Milestone?" and "ideas parked?" items added.
- `change-discipline` (→1.3.0): CLAUDE.md row added — rules of operation only, project knowledge belongs in STATE.md/context/memory.
- proto-init: fills the initial Milestone; after merging blocks into an existing CLAUDE.md, flags pre-existing project-knowledge sections with suggested new homes (owner decides — never moved automatically).

## 1.2.0 — 2026-07-11

Session-continuity upgrades: a position file, accountable decisions, and a per-file discipline map.

- New core `STATE.md` — one-screen position file (Next / Goal / Roadmap position / Standing / Waiting on); rewrite-in-place, ~60-line cap, stale-STATE-is-a-bug rule. New `state-protocol` block; `orient` (→1.2.0) starts there.
- Decisions log upgraded: permanent `DEC-###` numbers (highest found by grep across `archives/decisions-*.md` — survives rotation), entries frozen except **Status** and **Looking back** (result filled in once known), replacement chain for changed minds, worklog-style monthly rotation.
- New `change-discipline` block — one table stating how every file may change (rewrite / append / curate / sync / write-once).
- `worklog-protocol` (→1.2.0): entries name the decisions they enact by `DEC-###`.
- `memory-protocol` (→1.2.0): week-to-week state routes to STATE.md as well as context/worklog.
- Session-close checklist (→1.2.0): NOW refresh + decision logging and Looking-back backfill added.
- `connections.md`: per-row **Verified** date — an unverified row is a claim, not a fact.
- New `working-docs` module (`docs/`) for long-form working material: investigation write-ups, playbooks, plans, hand-off specs.
- proto-init: roadmap-stages interview question; fills STATE.md at init.
- Simplification pass — same capability, fewer moving parts:
  - Flattened `decisions/log.md` → `decisions.md` — one file needs no folder; matches `connections.md` at root.
  - Removed the `automation-spec` module and with it the `templates/` dir — the framework ships protocols, not document templates; the automations inventory stands alone.
  - `mirrors/` is no longer scaffolded at init — created on demand with the project's first mirror, along with a `register.md` table (`mirrors-lifecycle` →1.2.0).
  - Worklog entries dropped their **Next:** line — STATE.md's Next section is the single home of the forward pointer.
  - Dropped the `Project tracker:` header line from CLAUDE.md (connections.md owns URLs) and merged `LOCAL_ONLY_RULE` into `HARD_RULES` — placeholders 14 → 12.
  - Dropped the Auth column from connections.md; Notes absorbs it.
