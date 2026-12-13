# dotnet-personas

Spec-first .NET personas that hand off through OpenSpec
artifacts on disk rather than through conversation
context.

    description → spec-writer        → proposal.md, spec deltas, tasks.md
                → software-architect → design.md, waved + tagged tasks.md
                → engineers          → source, tests
                → quality-assurance  → tests, verification.md

Implementation is routed per task: the architect tags
each task `[backend]`, `[aspnet]` (server-rendered MVC /
Razor Pages) or `[blazor]`, and the orchestrator
delegates it to the matching engineer persona. An
untagged task is treated as a plan defect: untagged UI
work bounces back to the architect; anything else
routes to `backend-engineer`, flagged at the wave gate.

Each handoff has a machine-checkable gate:
`openspec validate --strict` after the spec and again
after the design, then `dotnet build` (zero warnings)
and `dotnet test` at every implementation wave.
For a change that resolves to OpenSpec's built-in
`spec-driven` schema, validate checks the spec
deltas and only the task-list format of `tasks.md`,
never `design.md`: a pass after the design shows
that no architect run broke the deltas, not that
the design is sound.

## Contents

| Component | Kind | Model / Effort | Writes |
|---|---|---|---|
| `spec-writer` | agent | opus / max | `openspec/changes/<id>/` only |
| `software-architect` | agent | opus / max | `design.md`, `tasks.md` only |
| `backend-engineer` | agent | opus / high | source + tests in assigned files |
| `aspnet-engineer` | agent | opus / high | source + tests in assigned files |
| `blazor-engineer` | agent | opus / high | source + tests in assigned files |
| `quality-assurance` | agent | fable / max | tests + `verification.md` only |
| `/dotnet-personas:feature` | command | n/a (orchestrates) | promotes the winning design (`quality` only), materialises its ADRs, ticks `tasks.md`, commits waves |

The Model / Effort column shows the frontmatter
defaults, which the `quality` profile uses unchanged;
the `value` profile overrides only the engineer and
QA models per-invocation. Model/effort rationale and
the profile table are in the repo root README.

## Requires

- An `openspec/` directory in the consuming repo
  (`openspec init`); project conventions the personas
  must follow go in the `context:` field of its
  `config.yaml`
- .NET SDK on PATH (`dotnet build` / `dotnet test` are
  the gates)
- Project house style in the consuming repo's
  `CLAUDE.md` — the personas defer to it, carrying
  only role-level fallbacks (e.g. QA's default test
  stack for projects that have none)

## Install

    /plugin marketplace add lgamorim/claude-plugins
    /plugin install dotnet-personas

## Use

Full pipeline, gated at every phase:

    /dotnet-personas:feature [quality|value] <feature description>

    /dotnet-personas:feature Add exports to the report page
    /dotnet-personas:feature value Add exports to the report page

The first word selects a cost profile when it is
exactly `quality` (the default: frontmatter models,
three architect briefs, two QA passes) or `value`
(single architect brief, `sonnet` engineers, `opus` QA —
rationale in the repo root README). The match is
case-sensitive; any other first word — a capitalised
`Value` included — means the entire text is the
feature description. A description genuinely starting
with the lowercase word `quality` or `value` would
lose that word to profile selection, so give it an
explicit `quality` prefix:

    /dotnet-personas:feature quality value stream mapping report
    /dotnet-personas:feature quality quality gate improvements

Or invoke personas individually — describe a feature and
ask for a spec (routes to spec-writer), point at an
approved change and ask for a design, etc.

## Boundaries are prose, not enforcement

Write restrictions ("QA never edits production code")
live in the agent prompts. They are followed, not
enforced. If drift appears, the hardening step is a
`PreToolUse` hook in this plugin that rejects `Write` /
`Edit` outside each persona's allowed paths — add it
when observed behaviour justifies it, not before.
