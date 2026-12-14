# claude-plugins

## Context

This repository exists to make role-based Claude Code
subagents ("personas") reusable across projects instead
of copy-pasted into each one. It is a **Claude Code
plugin marketplace**: a git repo with a
`.claude-plugin/marketplace.json` catalog at the root and
one directory per plugin. Projects opt in per plugin —
`/plugin marketplace add` once, `/plugin install` per
project — and improvements pushed here propagate to every
consumer via `/plugin marketplace update`.

The first plugin, `dotnet-personas`, encodes a
**spec-first development chain** for .NET/C# work:

    feature description
      → spec-writer         (product owner: OpenSpec change proposal)
      → software-architect  (design + waved, persona-tagged execution plan)
      → engineers           (implementation, parallel per wave, routed
                             per task tag: backend / aspnet / blazor)
      → quality-assurance   (adversarial verification)

The second plugin, `library-author`, is an independent
chain for **reusable .NET libraries**, where the
public surface is the product and behaviour is a
promise to every consumer:

    feature description
      → contract-writer      (behavioural contract: inputs, failures,
                              guarantees — as an OpenSpec change)
      → library-architect    (public surface, algorithm with reference,
                              waved execution plan)
      → library-engineer     (test-first implementation, XML docs)
      → verifier             (brute-force oracle, differential and
                              property tests; never reads the design)
      → performance-analyst  (benchmarks; measured growth against the
                              contract's complexity bound)

It shares the three commitments below with
`dotnet-personas` and depends on nothing in it: where
its personas reuse that plugin's wording, the copy is
maintained separately. Its own README covers its
artifacts, gates and reading boundaries.

Three design commitments shape everything in this repo:

1. **Artifacts are the message bus.** Subagents start
   with empty context; anything not written down is
   lost. Personas therefore hand off exclusively through
   files in `openspec/changes/<change-id>/` —
   `proposal.md`, spec deltas, `design.md`, `tasks.md`,
   `verification.md`. Every handoff is reviewable on
   disk, and any phase can be re-run in isolation.
2. **Machine-checkable gates between phases.**
   `openspec validate --strict` after spec and again
   after design, `dotnet build` with zero warnings and
   `dotnet test` after implementation. For a
   change that resolves to OpenSpec's built-in
   `spec-driven` schema, validate checks
   the spec deltas and only the task-list format of
   `tasks.md`, never `design.md`: a pass after design
   shows that no architect run broke the deltas, not
   that the design is sound. Structure is enforced by
   tools; judgment is reserved for human review at
   each gate.
3. **Roles here, house style in the consuming repo.**
   Plugins are copied to a cache at install time and
   cannot read files outside themselves. Personas
   therefore carry only role definitions — what an agent
   is responsible for, what it must never touch, how its
   output is verified. Project conventions reach agents
   through the consuming repo's own `CLAUDE.md`
   (sourced from `claude-rules`). Rule of thumb: if it
   changes when you switch repos, it belongs in
   `CLAUDE.md`; if it changes when you switch roles, it
   belongs here.

The default configuration is tuned for **quality over
cost**: frontier models throughout, effort maxed where
output is open-ended, and quality bought through
independent parallel samples (three architects with
competing briefs, two adversarial QA passes) rather
than through single runs thinking longer. A `value`
profile on the `/feature` command cuts cost two ways:
it collapses the architect fan-out to a single run
and drops the engineer and QA model tiers through
per-invocation overrides; persona files are never
touched (see Profiles below).

## Repository structure

    claude-plugins/
    ├── .claude-plugin/
    │   └── marketplace.json          # the catalog
    ├── .claude/
    │   └── rules/                    # rules for work on this repo
    │       ├── core/                 # workflow, copied from claude-rules
    │       ├── overlays/             # solo + agent review, same source
    │       └── project/              # this repo's own rules
    ├── .github/
    │   └── workflows/
    │       └── checks.yml            # persona drift check on push/PR
    ├── dotnet-personas/
    │   ├── .claude-plugin/
    │   │   └── plugin.json
    │   ├── agents/
    │   │   ├── spec-writer.md
    │   │   ├── software-architect.md
    │   │   ├── backend-engineer.md
    │   │   ├── aspnet-engineer.md
    │   │   ├── blazor-engineer.md
    │   │   └── quality-assurance.md
    │   ├── commands/
    │   │   └── feature.md            # /dotnet-personas:feature
    │   └── README.md
    ├── library-author/
    │   ├── .claude-plugin/
    │   │   └── plugin.json
    │   ├── agents/
    │   │   ├── contract-writer.md
    │   │   ├── library-architect.md
    │   │   ├── library-engineer.md
    │   │   ├── verifier.md
    │   │   └── performance-analyst.md
    │   ├── commands/
    │   │   └── feature.md            # /library-author:feature
    │   └── README.md
    ├── scripts/
    │   └── check-persona-drift.sh    # persona consistency gate
    ├── LICENSE                       # Apache-2.0
    └── README.md

## Plugins

| Plugin | Contents |
|---|---|
| `dotnet-personas` | spec-writer, software-architect, backend-engineer, aspnet-engineer, blazor-engineer, quality-assurance, `/feature` orchestrator |
| `library-author` | contract-writer, library-architect, library-engineer, verifier, performance-analyst, `/feature` orchestrator |

## Model and effort strategy

Effort tracks how **underdetermined the output is by the
inputs**, not how important the phase is.

### dotnet-personas

| Persona | Model | Effort | Rationale |
|---|---|---|---|
| spec-writer | opus | max | Open-ended: turns prose into requirements; most leveraged artifact in the chain |
| software-architect | opus | max | Open-ended: decisions with rejected alternatives; run 3× in parallel with competing briefs |
| backend-engineer | opus | high | Closed-ended: executes an approved plan. Deliberately NOT max — surplus reasoning re-litigates settled decisions and invites scope creep. If this persona needs max effort to succeed, the architect phase is under-delivering |
| aspnet-engineer | opus | high | Closed-ended executor, same rationale as backend-engineer; differs only in domain (server-rendered MVC / Razor Pages UI) |
| blazor-engineer | opus | high | Closed-ended executor, same rationale as backend-engineer; differs only in domain (Blazor components — render modes are fixed by the design, never chosen here) |
| quality-assurance | fable | max | Adversarial falsification; run 2× with different briefs. Model deliberately differs from backend-engineer so verifier and implementer do not share blind spots |

### library-author

| Persona | Model | Effort | Rationale |
|---|---|---|---|
| contract-writer | opus | max | Open-ended: turns a description into the contract everything downstream is measured against. It defines the problem and does not solve it, and the user reviews it line by line at the first gate |
| library-architect | fable | max | The hardest reasoning in the chain: algorithm choice, invariants and a complexity argument, where an error cannot be recovered downstream; and a public surface that cannot be withdrawn once shipped. Run 3× in parallel with competing briefs |
| library-engineer | opus | high | Closed-ended: executes an approved surface and design test-first. Deliberately NOT max, for the reason given for backend-engineer above |
| verifier | fable | max | Adversarial falsification with an oracle written from the contract alone; run 2× as the `contract` and `implementation` passes. Model deliberately differs from library-engineer. It shares a model with library-architect, which is accepted because the verifier never reads the design and its oracle is brute force, not the chosen algorithm |
| performance-analyst | opus | high | Bounded: the benchmarks follow from the complexity bound and the public surface, and the verdict is a ratio comparison |

Under `/library-author:feature value`, the architect
fan-out collapses to one balanced run, library-engineer
runs on `sonnet` and verifier on `opus`, both passed
per invocation; contract-writer and
performance-analyst are unchanged. Both verifier
passes survive, for the reason given for the QA passes
below, and verifier and implementer never share a
model tier in either profile. The profile and config
caveats below apply to both plugins.

### Profiles

`/dotnet-personas:feature` accepts an optional first
argument selecting a cost profile; the
`dotnet-personas` table above is its `quality`
default. Profiles vary delegation
models, fan-out, and the Phase 2 mechanics that exist
only because of fan-out (competing briefs, synthesis,
promotion); effort never varies — it tracks how
underdetermined a persona's output is, which no
profile changes, so each persona's frontmatter
effort applies in every profile.

| Persona | quality (default) | value |
|---|---|---|
| spec-writer | frontmatter (opus); 1 run | frontmatter (opus); 1 run |
| software-architect | frontmatter (opus); 3 competing briefs + optional hybrid run | frontmatter (opus); 1 run, single balanced brief |
| engineers | frontmatter (opus) | `sonnet` passed per-invocation |
| quality-assurance | frontmatter (fable); 2 adversarial passes | `opus` passed per-invocation; 2 adversarial passes |

Why `value` cuts where it cuts:

- The spec is the quality ceiling, so spec-writer is
  untouched.
- Architecture is the most open-ended output, so it
  keeps the frontier model; what `value` gives up is
  breadth of exploration — the three competing
  designs are mutually exclusive candidates, only one
  of which survives, so a single balanced brief still
  yields a complete design, just from a narrower
  search.
- Implementation is closed-ended execution of an
  approved plan, so engineers drop to sonnet.
- The two QA briefs are additive, not alternatives:
  both defect lists merge into the deliverable, so
  cutting a pass would cut coverage outright. Both
  passes survive and the model drops instead
  (fable → opus). Verifier and implementer never share
  a model tier in either profile.
- The Phase 4 → 3 → 4 re-verification loop is kept in
  both profiles: it only costs when defects exist.

Profile caveats:

- Effort does not vary per profile. Frontmatter
  `high`/`max` carries over to whatever model the
  profile passes; on a tier that does not support it,
  the runtime warns or falls back — expected, not a
  defect.
- The `CLAUDE_CODE_SUBAGENT_MODEL` env var below
  trumps per-invocation models too, so exporting it
  silently flattens the model tiering of both
  profiles; the fan-out difference survives.

Config caveats (verify once per machine):

- `effort` frontmatter overrides the session level but
  NOT the `CLAUDE_CODE_EFFORT_LEVEL` environment
  variable. If that variable is exported anywhere, the
  per-agent tiering is silently dead.
- Model resolution order is env var
  (`CLAUDE_CODE_SUBAGENT_MODEL`) → per-invocation
  parameter → frontmatter → session model. Under the
  `quality` profile the `/feature` command instructs
  the orchestrator never to pass a per-invocation
  model for this reason; the `value` profile
  deliberately occupies the per-invocation slot, which
  the env var still trumps.
- `xhigh`/`max` effort are not supported on every model
  tier; on unsupported tiers they warn or fall back.
- Misspelled frontmatter fields fail silently. After
  install, run each agent once and confirm model and
  effort took effect (check the agent detail in
  `/agents` or the run view).

## Bootstrap

A consuming repo enables one of the two plugins:
`library-author` when its product is a reusable
library, `dotnet-personas` for any other .NET repo.
The steps below are written for `dotnet-personas`
and say where `library-author` differs.

### 1. Prepare the consuming repo (once per repo)

    dotnet new sln ...                # or an existing solution
    openspec init                     # creates openspec/ and its config.yaml
    # put project conventions in the `context:` field of config.yaml
    # ensure CLAUDE.md carries the house style (from claude-rules)

The personas assume: `openspec/` at the repo root,
`dotnet build` and `dotnet test` runnable from the root,
and warnings treated as errors in the build.

`library-author` assumes more than this; the Requires
section of its README lists all of it.

### 2. Install the plugin (once per repo)

In a Claude Code session inside the consuming repo:

    /plugin marketplace add lgamorim/claude-plugins
    /plugin install dotnet-personas

For a library repo, the second command is instead the
one below, and the plugin holds five personas, not
six:

    /plugin install library-author

Confirm with `/agents` — the six personas should list
with their models. Later, to pull persona improvements:

    /plugin marketplace update lgamorim-plugins

Note the two identifiers: `add` takes the GitHub repo
path, while `update` takes the marketplace `name` field —
`lgamorim-plugins`, not `claude-plugins`, because
validation rejects names reserved/too close to official
ones. The repo name and install path are unaffected.

### 3. Run a feature end-to-end (new session)

    /dotnet-personas:feature Add a validation report to the level pipeline

Or, on the cheaper profile:

    /dotnet-personas:feature value Add a validation report to the level pipeline

For a library repo the command is
`/library-author:feature`, which takes the same
optional profile word:

    /library-author:feature Add single-source shortest distances for non-negative weights

Either orchestrator stops for approval after every
phase. The phases of `dotnet-personas` are:

1. **Spec** — review `proposal.md` and the deltas;
   answer Open Questions. Nothing proceeds until
   `openspec validate --strict` passes AND you approve.
2. **Design** — three architects run with competing
   briefs, each writing to its own `design.<brief>.md`
   / `tasks.<brief>.md`; you pick from a decision
   table — one design wholesale, or a hybrid via one
   further architect run. The winner becomes the
   canonical `design.md` / `tasks.md`; rejected designs
   are deleted without residue. Before implementation,
   `openspec validate --strict` runs again. For a
   change that resolves to OpenSpec's built-in
   `spec-driven` schema, its checks include the spec
   deltas and the task-list format of `tasks.md`, and
   it never reads `design.md`, so a pass says nothing
   about the design itself.
   (Under `value`, one architect with a balanced brief
   writes the canonical files directly; the same
   validation gate applies before implementation.)
3. **Implement** — engineers run per wave, parallel
   only across disjoint files; the gate is a clean
   build and green tests re-run by the orchestrator,
   which then ticks the wave's tasks and commits it
   (engineers never commit or tick — both race in a
   shared tree).
4. **Verify** — two adversarial QA passes, each with
   its own verification report and test files, produce
   a merged defect list; defects route back to Phase 3
   (verification re-runs after fixes), spec/design
   defects route back to their owning persona.
   Downstream never patches upstream.

Personas can equally be used à la carte — ask for a spec
without the pipeline and the spec-writer routes in on
its own description.

The phases of `library-author` are contract, design,
implement, verify and, for a change that adds or
modifies a complexity bound, performance. The Gates
section of its README gives what each one gates on.

### Local development of the plugin itself

    claude --plugin-dir ./dotnet-personas   # try without installing
    claude --plugin-dir ./library-author
    claude plugin validate .                # validate marketplace + plugin
    claude plugin validate ./dotnet-personas  # then each plugin alone
    claude plugin validate ./library-author
    sh scripts/check-persona-drift.sh       # persona consistency gate
    dash scripts/check-persona-drift.sh     # the same gate under dash

Agent files cannot include shared content, so the
engineer personas carry verbatim copies of their
Process, Rules and Report back sections, and the two
frontend personas share their Domain rules preamble
word for word. The drift check fails when any copy
diverges, or when an engineer's task tag is not wired
into the architect, the orchestrator and the plugin
README — adding an engineer persona means satisfying
it for the new tag. In `library-author` the three
personas that write into the shared working tree carry
a verbatim Shared working tree section; the check
fails when a copy diverges; when a persona's
frontmatter lacks a key, names the persona differently
from its file, or gives a model or effort that
disagrees with the tables in the plugin README or
this one; when a cell of the orchestrator's profile
table passes a model under `quality`, passes none to
the engineer or the verifier under `value`, or passes
one that differs from either README; when the word
`sonnet`, `opus`, `haiku` or
`fable` stands in the orchestrator outside a row of
that table; when the phrases by which a phase points
at the engineer's or the verifier's row are not in
the sections they belong to, once each; or when a
name that one file writes and another reads — a
scenario kind, a requirement prefix, a task field, a
brief, a report file or section, a marker line — is
missing from a file that depends on it. That last
group tests presence only, not what the sentence
around the name says. CI runs it on every push and
pull request.

### Contributing to this repo

Work on this repo follows the rules in
`.claude/rules/`. The modules in `core/` and
`overlays/` are verbatim copies from `claude-rules` and
are never edited here; `project/` holds this repo's
own rules.

- Every change is made on a `feature/` branch and
  reaches `master` as one squash commit, with no pull
  request.
- One agent implements the change and ends with a
  handoff summary. A separate agent, which has that
  summary and none of the implementer's context,
  reviews the branch's diff against `master`. The
  maintainer adjudicates the findings and alone
  approves the squash-merge.
- Before the handoff, the implementer runs the
  `claude plugin validate` and drift-check commands
  above on the committed branch tip; each must exit
  0. It also checks that every line in a plugin's
  `agents/` and `commands/` files is at most 60
  characters, line ending excluded, outside YAML
  frontmatter and table rows.

`.claude/rules/project/review.md` states these checks,
what a review judges, and which findings call for a
fix before the squash-merge.

## Known limitations, by design

- **Write boundaries are prose.** "QA never edits
  production code" is instruction, not enforcement.
  In `library-author` the orchestrator compares
  `git status` with the paths each phase allows, at
  every gate: that detects a write outside them after
  the fact and prevents none. `dotnet-personas` has no
  such check and relies on what each agent reports.
  Neither plugin can detect a read. Harden with a
  `PreToolUse` hook once real drift is observed.
- **Subagents cannot ask questions mid-task.** The
  Open Questions section that the spec-writer and the
  contract-writer write is the only escalation
  channel. Every other persona reports what it cannot
  settle instead of guessing: architects, engineers
  and the performance-analyst STOP, while QA and the
  verifier name the gap in their report.
- **Engineers share one working tree.** Parallel
  build/test runs can see a sibling's half-finished
  work or contend on `obj/`/`bin/`; personas report
  such failures as sibling interference, and the
  orchestrator's own gate run settles them. Worktree
  isolation is on the roadmap.
- **`version` is intentionally omitted** from
  plugin.json so consumers always get the latest commit
  (Claude Code uses the git SHA as the version).
  Introduce semver only if a plugin gains external
  consumers.
- **Quality ceiling is the spec, not the model tier.**
  A vague spec verified at max effort is still a vague
  spec, verified expensively. The Phase 1 gate is where
  human attention pays most.

## Roadmap

- `PreToolUse` hooks hard-enforcing per-persona write
  boundaries
- `unity-personas` plugin (unity-engineer,
  level-designer)
- Dynamic-workflow variant of Phase 3 — each task's
  engineer in an isolated worktree, removing the
  sibling-interference caveat — once wave sizes
  justify it (one agent per task is already how
  Phase 3 runs)
