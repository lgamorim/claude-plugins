# library-author

Contract-first personas for building a reusable .NET
library. A library's public surface is its product and
its behaviour is a promise to every consumer, so the
chain fixes both on disk before any code exists, and
checks the code against them with a party that never
saw the design.

    description → contract-writer     → proposal.md, spec deltas
                → library-architect   → surface.md, design.md, tasks.md
                → library-engineer    → source, example tests, XML docs
                → verifier            → oracle + property tests, verification reports
                → performance-analyst → benchmarks, performance.md, baseline

All artifacts live in `openspec/changes/<change-id>/`.
This plugin does not depend on `dotnet-personas` and
is installed without it; the two are separate chains
for different kinds of repository. Parts of the role
wording here began as copies of that plugin's. The
copies are maintained separately: no check compares
the two plugins, and a change to one is not owed to
the other.

## Contents

| Component | Kind | Model / Effort | Writes |
|---|---|---|---|
| `contract-writer` | agent | opus / max | `proposal.md` and spec deltas only |
| `library-architect` | agent | fable / max | `surface.md`, `design.md`, `tasks.md` only |
| `library-engineer` | agent | opus / high | source, tests and XML docs in assigned files |
| `verifier` | agent | fable / max | its own test files + verification report only |
| `performance-analyst` | agent | opus / high | benchmark project, `performance.md`, baseline |
| `/library-author:feature` | command | n/a (orchestrates) | promotes the winning design (`quality` only), ticks `tasks.md`, writes `defects.md`, `stops.md` and `run.md`, commits each phase |

The Model / Effort column shows the frontmatter
defaults, which the `quality` profile uses unchanged;
the `value` profile overrides only the engineer and
verifier models per invocation. The rationale is in
the repo root README.

## The contract

The contract is an OpenSpec change: requirements
phrased with SHALL, each with scenarios. Three
conventions make that form carry a library contract.

Every scenario name ends with its kind, and the kind
decides who verifies it:

| Kind | Means | Verified by |
|---|---|---|
| `(property)` | holds for every input of a stated class | verifier: differential test against a brute-force oracle |
| `(example)` | one concrete input and its exact result | library-engineer writes it first; verifier fills gaps |
| `(measurement)` | how time or space grows with input size | performance-analyst |

A MODIFIED requirement keeps the scenario names its
current spec holds: `openspec validate` refuses a
MODIFIED block that drops or renames one. A name
written without a kind, in a spec this plugin did not
write, therefore keeps none, and the verifier tests
that scenario.

A requirement that states a bound states one bound and
is named `Complexity: <operation>, time` or
`Complexity: <operation>, space`; a change that adds
or modifies either is what turns Phase 5 on.

`proposal.md` carries two index tables.
`## Input classes` has a row for every class in the
contract-writer's checklist and every class the
project lists, each pointing at the requirement that
decides it, saying why it does not apply, or pointing
at an open question when the description is silent;
the Phase 1 gate lets no open-question row through.
`## Guarantees` has a row for time bound, space bound,
determinism, input mutation and thread safety, each
pointing at a requirement or reading `not guaranteed`.
Silence never stands for an answer.

## Who may read what

| Artifact | Engineer | Verifier, `contract` pass | Verifier, `implementation` pass | Analyst |
|---|---|---|---|---|
| contract (`proposal.md`, deltas, current specs) | yes | yes | yes | yes |
| `surface.md` | yes | yes | yes | yes |
| `design.md` | yes | never | never | yes |
| production source | yes | never | yes | yes |

`surface.md` is a separate file so the verifier can
learn how to call the library — signatures, generic
constraints, exception types — without learning how it
works. Expected behaviour always comes from the
contract.

## Gates

The orchestrator runs every gate itself; an agent's
report is never a gate result.

| Phase | Gate |
|---|---|
| 1 Contract | `openspec validate --strict`; every scenario carries a kind, except a name a MODIFIED requirement keeps from its current spec; open questions answered |
| 2 Design | `openspec validate --strict` still passes (for a change that resolves to OpenSpec's built-in `spec-driven` schema, its checks include the spec deltas and, of `tasks.md`, only the task-list format, and it never reads `proposal.md`, `surface.md` or `design.md`); every requirement appears in a task; no file twice in a wave; every behaviour task owns a test file; every superseded verifier test is planned for deletion, and no task plans a new one |
| 3 Implement, per wave | `dotnet build` (zero warnings), `dotnet test`, `dotnet pack` |
| 4 Verify | `dotnet build`, `dotnet test`; every defect fixed, or — only when no failing test shows it — accepted by the user with a reason, a scenario the verifier could not test counting as a defect; nothing written but the reports and this change's verifier files |
| 5 Performance | benchmark project builds; the smoke run lists every benchmark and reports none with issues; the user reviews each verdict |

Every phase also ends with a boundary check: the paths
`git status` lists must be the ones that phase's
persona may write. Each gate needs the user's approval
before the next phase opens.

What the orchestrator has to know in a later phase and
no persona's file holds, it writes to `run.md` in the
change directory: the paths that were in the tree
before the run, what a persona reported as not done,
and the benchmark methods an engineer deleted. A
session that is summarised or resumed between two
phases reads them from disk.

A defect in an earlier artifact sends the pipeline
back to the persona that owns it — the contract-writer
or the library-architect — or into a fix round by the
library-engineer. The pipeline then passes every later
gate again, with fresh verifier runs; commits already
made stand, and a revised plan adds tasks without
reopening ticked ones. A persona that stops on a
defect in another's artifact has its report written
to `stops.md`, word for word, so that the run it
causes is given a file like every other. An architect
that stops on a contract defect before any design is
committed leaves none behind: after the contract is
revised, the design phase starts again as the profile
runs it. Routes of
different kinds chosen at one gate run as one pass:
the fix round first, then the contract and design
revisions, then verification once. A revision starts
by deleting the change's own verifier tests, which
were written against what it is about to change and
which the next verifier runs write again.

The verifier's tests live in verifier files, one per
pass, named after the change and the pass
(`AddShortestDistancesContractVerification.cs`), and
each test carries a
`// Requirement: <capability>/<name>` comment line for
every requirement its expected result depends on,
`<capability>` being the spec's path under `specs/`,
which has more than one part for a nested spec. A
later change that modifies or removes a requirement
finds the old tests by that line: its architect plans
their deletion, its engineer deletes them, and its
own verifier writes new ones — for the changed
requirement and for the unchanged requirements of the
same operation, since a deleted oracle test checked
those too. A test whose verifier left a line out is
not found that way; when it fails a gate, the user
decides whether an engineer deletes it. Those two
deletions are the only edits a persona makes to
another change's verifier file.

Phase 5 runs only for a change that adds or modifies
a `Complexity:` requirement; a bound the change
removes is not measured. Its verdict advises: growth
measured on
one machine can show that a bound is exceeded, not
prove that it holds, and it cannot tell a bound from
the same bound with an extra logarithmic factor.

Benchmarks are the performance-analyst's, with one
exception. An existing benchmark that uses a member
the change removes or alters would stop its wave
building, so the architect plans that file into the
task and lists every edit to it, as the code the
engineer will type. A benchmark method is deleted
only when the contract no longer states an operation
it measures, or the surface can no longer build its
input. The engineer makes the listed edits and no
other.

## Requires

- An `openspec/` directory in the consuming repo
  (`openspec init`; the conventions above were
  checked against `openspec validate --strict` in
  OpenSpec 2.2.0). The project's domain input classes — for a graph
  library: self-loops, parallel edges, disconnected
  graphs, negative cycles — go in the `context:` field
  of `openspec/config.yaml`, as a list under a line
  reading `Input classes:`, where the contract-writer
  reads them.
- .NET SDK on PATH, with `dotnet build`, `dotnet test`
  and `dotnet pack` runnable from the repo root and
  warnings treated as errors.
- House style in the consuming repo's `CLAUDE.md`. The
  personas defer to it for the test framework, the
  project layout, the location of benchmark projects
  and where baselines are recorded. The
  performance-analyst stops when `CLAUDE.md` names no
  location for benchmark projects.
- A clean working tree and a branch the consuming
  repo's rules allow commits on. The orchestrator
  commits after each gate and never merges, pushes or
  archives.

## Install

    /plugin marketplace add lgamorim/claude-plugins
    /plugin install library-author

Installed beside `dotnet-personas` in one repo, the
descriptions of the two chains' first personas both
fit a feature description, and nothing in either
plugin decides which of them a session then delegates
to. Enable one of them per repo.

## Use

Full pipeline, gated at every phase:

    /library-author:feature [quality|value] <feature description>

    /library-author:feature Add single-source shortest distances for non-negative weights
    /library-author:feature value Add a vertex-count property to the graph type

The first word selects a cost profile when it is
exactly `quality` (the default) or `value`; the match
is case-sensitive, and any other first word means the
whole text is the description. A description that
starts with the lowercase word `quality` or `value`
needs an explicit profile in front of it.

| | quality | value |
|---|---|---|
| library-architect | 3 runs, briefs `ergonomics`, `performance`, `generality` | 1 run, balanced brief |
| library-engineer | opus | sonnet |
| verifier | fable, 2 passes | opus, 2 passes |

The personas also work one at a time: ask for a
contract for a described capability, or point the
verifier at an implemented change.

## Boundaries are prose, checked after the fact

What a persona may read and write is stated in its
prompt. Nothing stops a write outside it; the boundary
check at each gate detects one afterwards, from
`git status`. Reads are not detectable at all: that
the `contract` pass never opened `design.md` rests on
the instruction. A `PreToolUse` hook that rejects such
reads and writes is the hardening step, to be added
when a run shows the instruction being broken.
