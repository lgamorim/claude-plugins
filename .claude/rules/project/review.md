# Review and handoff rules

## What a review judges

A change adds every paragraph or list item it creates or edits.

- A change keeps the three design commitments in the root
  `README.md`.
- Prose that two agents would follow differently is a defect: a
  hedge, an undefined term, or a choice with no stated selector. The
  finding names the two concrete outputs the agents would produce;
  "could be read two ways" alone is not a finding.
- A plugin's agents, commands and README do not contradict each other
  or the root `README.md`. The finding names both locations.
- Each plugin works installed alone: no agent or command in it names,
  reads or invokes a file, agent or command of another plugin. A
  change adds to a plugin's agents no paragraph or list item that
  appears word for word in another plugin's agents.
- Plugin content carries no house style: by the rule of thumb in the
  root `README.md`, what changes when you switch repos belongs in the
  consuming repo's `CLAUDE.md`. Exempt is a role-level fallback: a
  default a persona needs to produce its own role's output, applied
  only where the consuming repo sets none, such as QA's fallback test
  stack. A naming, formatting or folder-layout default is house style
  even as a fallback.
- When a change adds a paragraph or list item that then stands word
  for word in two or more files of one plugin, a check in
  `scripts/check-persona-drift.sh` compares the copies. A heading,
  or a line that ends in a colon and introduces a list, is exempt.
  No check there passes whatever the files say; a finding against
  one names an edit it should fail on but passes.
- A claim about how OpenSpec, the dotnet CLI, BenchmarkDotNet or
  Claude Code behaves is checked by running the tool, never taken
  from memory or from the handoff summary, and the message of the
  commit that adds the claim names the release that ran. A claim the
  reviewer could not run is reported as unverified, not as false.
- Commit messages follow `core/workflow-core.md`.

The review does not re-raise an item the maintainer lists as already
adjudicated.

## Checks before the handoff

The implementer runs these on the committed branch tip before writing
the handoff summary, and lists each run with its result there. A
failure is fixed or named in the summary as a deliberate deviation.

- `sh scripts/check-persona-drift.sh`, and again as
  `dash scripts/check-persona-drift.sh`. Each exits 0.
- `claude plugin validate .`, and `claude plugin validate ./<plugin>`
  for each plugin `.claude-plugin/marketplace.json` lists. Each exits
  0, and the summary lists the warnings it prints.
- The line-width rule in `project/plugin-files.md`, on every file in
  a plugin's `agents/` and `commands/` folders.

## Which findings block the squash-merge

Only a finding of one of these kinds calls for a fix before the
squash-merge, and the review names which kind:

- a loop with no exit;
- a gate the orchestrator cannot run as written;
- a contradiction on a main path: a route a `/feature` run takes
  when no persona stops and every gate passes the first time it runs;
- work lost without the user seeing it.

Every other finding is reported as non-blocking, with how likely it
is, stated as what must happen for it to occur. A non-blocking
finding does not by itself call for another fix round. The maintainer
still adjudicates every finding and alone approves the squash-merge;
an agent given that approval merges, whatever findings remain open.
