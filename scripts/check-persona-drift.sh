#!/usr/bin/env sh
# Persona consistency gate.
#
# Agent files cannot include shared content, so the
# engineer personas carry verbatim copies of their
# shared sections, and the task-tag taxonomy is spelled
# out in three prose locations. Nothing but this script
# stops those copies drifting apart. It fails when:
#   1. Process / Rules / Report back differ across the
#      engineer personas,
#   2. the Domain rules preamble differs between the
#      frontend personas, or
#   3. an engineer's task tag ([backend], [aspnet], ...)
#      is missing from the architect, the orchestrator,
#      or the plugin README.
#
# library-author has one engineer and no task tags; its
# duplication lies elsewhere. There the script fails
# when:
#   4. the Shared working tree section differs across
#      the three personas that write into the tree,
#   5. a persona's frontmatter model or effort disagrees
#      with the plugin README or the root README table,
#   6. a scenario kind ((property), (example),
#      (measurement)) is missing from a file whose role
#      depends on it, or
#   7. a verifier pass is missing from the verifier or
#      its report name from the orchestrator,
#   8. a persona's frontmatter lacks name, description
#      or tools, or its name differs from its filename
#      — the runtime routes by the name,
#   9. a cell of the orchestrator's profile table
#      has the wrong form — under quality every
#      persona uses its frontmatter model, under
#      value the engineer and the verifier are
#      passed one and the others use theirs — or a
#      model passed there disagrees with the plugin
#      README or the root README; the word sonnet,
#      opus, haiku or fable
#      stands in the orchestrator outside a row of
#      that table; or the phrases that point at the
#      engineer's and the verifier's row are not
#      where they belong, counted per section of the
#      orchestrator, or
#  10. a name that one file writes and another reads —
#      a requirement prefix, a task field, a brief, a
#      file name, a report section, a marker line —
#      is missing from a file that depends on it.
# Checks 6, 7 and 10 test that a token is present in a
# file. They do not test that the sentence around it
# still says the same thing.
# Line endings are normalised before comparing, so only
# content drift fails.
set -eu
cd "$(dirname "$0")/.."

agents=dotnet-personas/agents
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
status=0

# Body of section $2 in file $1, \r stripped. Exits
# nonzero when the heading is absent, so a renamed
# heading cannot pass as two identical empty sections.
extract() {
  awk -v h="$2" '
    {sub(/\r$/, "")}
    $0 == h {found = 1; on = 1; next}
    /^## /  {on = 0}
    on      {print}
    END     {exit !found}
  ' "$1"
}

check_section() {
  h=$1; ref=$2; shift 2
  if ! extract "$agents/$ref" "$h" >"$tmp/ref"; then
    echo "FAIL: section '$h' missing from $ref"
    status=1
    return
  fi
  for f in "$@"; do
    if ! extract "$agents/$f" "$h" >"$tmp/cur"; then
      echo "FAIL: section '$h' missing from $f"
      status=1
      continue
    fi
    if ! diff -u "$tmp/ref" "$tmp/cur" >"$tmp/diff"; then
      echo "FAIL: '$h' drifted between $ref and $f"
      cat "$tmp/diff"
      status=1
    fi
  done
}

engineers="backend-engineer.md aspnet-engineer.md blazor-engineer.md"
for h in "## Process, in order" "## Rules" "## Report back"; do
  # shellcheck disable=SC2086
  check_section "$h" $engineers
done

# The frontend personas share their Domain rules
# preamble (heading up to the "Invariants:" marker)
# word for word.
preamble() {
  awk '
    {sub(/\r$/, "")}
    /^## Domain rules$/ {on = 1; next}
    /^Invariants:$/     {on = 0}
    on                  {print}
  ' "$1"
}
preamble "$agents/aspnet-engineer.md" >"$tmp/a"
preamble "$agents/blazor-engineer.md" >"$tmp/b"
if ! [ -s "$tmp/a" ]; then
  echo "FAIL: Domain rules preamble missing from aspnet-engineer.md"
  status=1
elif ! diff -u "$tmp/a" "$tmp/b" >"$tmp/diff"; then
  echo "FAIL: Domain rules preamble drifted between aspnet and blazor"
  cat "$tmp/diff"
  status=1
fi

# Every engineer persona's tag must be wired into the
# places that route it. Tags derive from filenames, so
# adding <name>-engineer.md demands the wiring for
# [<name>] automatically.
for f in "$agents"/*-engineer.md; do
  tag=$(basename "$f" -engineer.md)
  for doc in "$agents/software-architect.md" \
             dotnet-personas/commands/feature.md \
             dotnet-personas/README.md; do
    if ! grep -q "\[$tag\]" "$doc"; then
      echo "FAIL: tag [$tag] not mentioned in $doc"
      status=1
    fi
  done
done

# ---- library-author ----
agents=library-author/agents
la_readme=library-author/README.md
la_command=library-author/commands/feature.md

check_section "## Shared working tree" \
  library-engineer.md verifier.md performance-analyst.md

# Value of frontmatter key $2 in file $1; empty when the
# key is absent.
frontmatter() {
  awk -v k="$2:" '
    {sub(/\r$/, "")}
    /^---$/          {n++; next}
    n == 1 && $1 == k {print $2; exit}
  ' "$1"
}

# Fails unless file $2 contains the fixed string $1.
need() {
  if ! grep -qF -- "$1" "$2"; then
    echo "FAIL: '$1' not found in $2"
    status=1
  fi
}

# Frontmatter is what the runtime obeys; the two README
# tables are what a reader believes. Persona names come
# from filenames, so a new persona demands both rows.
for f in "$agents"/*.md; do
  name=$(basename "$f" .md)
  if [ "$(frontmatter "$f" name)" != "$name" ]; then
    echo "FAIL: frontmatter name is not '$name' in $f"
    status=1
  fi
  for key in description tools; do
    if [ -z "$(frontmatter "$f" "$key")" ]; then
      echo "FAIL: frontmatter key '$key' missing from $f"
      status=1
    fi
  done
  model=$(frontmatter "$f" model)
  effort=$(frontmatter "$f" effort)
  if [ -z "$model" ] || [ -z "$effort" ]; then
    echo "FAIL: model or effort missing from $f"
    status=1
    continue
  fi
  need "| \`$name\` | agent | $model / $effort |" "$la_readme"
  need "| $name | $model | $effort |" README.md
done

# Each scenario kind must be known to the persona that
# writes it, the personas that act on it, the
# orchestrator that gates on it, and the README.
for kind in property example measurement; do
  for doc in "$agents/contract-writer.md" \
             "$agents/verifier.md" \
             "$la_command" "$la_readme"; do
    need "($kind)" "$doc"
  done
done
need "(example)" "$agents/library-engineer.md"
need "(measurement)" "$agents/performance-analyst.md"

# The orchestrator assigns each verifier pass by name and
# gives it a report file; the verifier defines the pass.
for pass in contract implementation; do
  need "- \`$pass\` —" "$agents/verifier.md"
  need "verification.$pass.md" "$la_command"
done

# The value profile's models are stated once in the
# orchestrator, in its profile table, and repeated in
# both READMEs. The phases refer to the table; a model
# named in a phase is a second statement, which can
# disagree with the first without failing any
# comparison, so one of the four model words outside
# a table row fails here, with or without backticks.
# A model this list does not hold is not caught.
#
# Each cell of the table is read from its own column: a
# model in the quality column, or the two cells of a row
# exchanged, changes what runs and must not pass as the
# value model.

# Cell $2 of persona $1's row in the profile table: 3 is
# the quality column, 4 the value column. Empty when the
# table has no row for the persona.
profile_cell() {
  awk -F'|' -v p=" $1 " -v c="$2" '
    {sub(/\r$/, "")}
    /^\|/ && $2 == p {print $c; exit}
  ' "$la_command"
}

# The model cell $1 passes: the word in backticks after
# "pass". Empty when the cell passes none.
passed_model() {
  printf '%s\n' "$1" |
    sed -n 's/^ pass `\([a-z0-9-]*\)`.*$/\1/p'
}

# Succeeds when cell $1 leaves the model to the
# frontmatter: it starts with those words and holds no
# backtick, so it names no model.
uses_frontmatter() {
  case $1 in
    *'`'*) return 1 ;;
    " frontmatter model"*) return 0 ;;
    *) return 1 ;;
  esac
}

for f in "$agents"/*.md; do
  name=$(basename "$f" .md)
  if ! uses_frontmatter "$(profile_cell "$name" 3)"; then
    echo "FAIL: quality cell of $name is not 'frontmatter model' in $la_command"
    status=1
  fi
  value=$(profile_cell "$name" 4)
  case $name in
    library-engineer|verifier)
      if [ -z "$(passed_model "$value")" ]; then
        echo "FAIL: value cell of $name passes no model in $la_command"
        status=1
      fi
      ;;
    *)
      if ! uses_frontmatter "$value"; then
        echo "FAIL: value cell of $name is not 'frontmatter model' in $la_command"
        status=1
      fi
      ;;
  esac
done
eng=$(passed_model "$(profile_cell library-engineer 4)")
ver=$(passed_model "$(profile_cell verifier 4)")
if [ -n "$eng" ] && [ -n "$ver" ]; then
  eng_fm=$(frontmatter "$agents/library-engineer.md" model)
  ver_fm=$(frontmatter "$agents/verifier.md" model)
  need "| library-engineer | $eng_fm | $eng |" "$la_readme"
  need "| verifier | $ver_fm, 2 passes | $ver, 2 passes |" \
    "$la_readme"
  need "runs on \`$eng\` and verifier on \`$ver\`" README.md
fi
if awk '
  {sub(/\r$/, "")}
  /^\|/ {next}
  tolower($0) ~ /(^|[^a-z])(sonnet|opus|haiku|fable)([^a-z]|$)/ {
    print FILENAME ":" FNR ": " $0; bad = 1 }
  END {exit !bad}
' "$la_command"; then
  echo "FAIL: model named outside the profile table in $la_command"
  status=1
fi

# A phase points at a row with the phrase "the table's
# <persona> model". Which row each section points at
# is counted, so a phase that points at the wrong row,
# or loses its phrase, fails. Lines are joined first: a
# phrase wrapped over two lines is still one phrase.
# Sections are the text before Phase 1, each phase,
# Routes backward (which holds the fix round) and
# Close. Each count is engineer,verifier.
want="intro:1,1 P3:1,0 P4:0,1 R:1,0"
got=$(awk '
  {sub(/\r$/, "")}
  /^Phase [0-9]/     {sec = "P" $2}
  /^Routes backward/ {sec = "R"}
  /^Close/           {sec = "C"}
  {
    k = (sec == "" ? "intro" : sec)
    sub(/^ +/, "")
    text[k] = text[k] " " $0
  }
  END {
    n = split("intro P1 P2 P3 P4 P5 R C", order, " ")
    for (i = 1; i <= n; i++) {
      t = text[order[i]]
      e = gsub(/the table.s library-engineer model/, "", t)
      v = gsub(/the table.s verifier model/, "", t)
      if (e || v) out = out " " order[i] ":" e "," v
    }
    print substr(out, 2)
  }
' "$la_command")
if [ "$got" != "$want" ]; then
  echo "FAIL: table references in $la_command are '$got', not '$want'"
  status=1
fi

# Names one file writes and another reads. Each line is
# a token, then the files that must contain it.
needs() {
  token=$1; shift
  for doc in "$@"; do
    need "$token" "$doc"
  done
}
cw=$agents/contract-writer.md
ar=$agents/library-architect.md
en=$agents/library-engineer.md
ve=$agents/verifier.md
pa=$agents/performance-analyst.md
needs 'Complexity: <operation>, time'  "$cw" "$la_readme"
needs 'Complexity: <operation>, space' "$cw" "$la_readme"
needs '`, time`'            "$pa"
needs '`, space`'           "$pa"
needs '`Complexity:`'       "$cw" "$ar" "$en" "$pa"
needs '`Complexity: …`'     "$la_command"
needs '`files:`'            "$ar" "$en" "$la_command"
needs '`tests:`'            "$ar" "$en" "$la_command"
needs '`requirements:`'     "$ar" "$en" "$la_command"
needs '`// Requirement: <capability>/<name>`' \
  "$ve" "$ar" "$en" "$la_command" "$la_readme"
needs '`Verification`'      "$ve" "$ar" "$en" "$la_command"
needs '`ContractVerification`'       "$la_command"
needs '`ImplementationVerification`' "$la_command"
needs '`defects.md`'        "$la_command" "$en"
needs '| # | Requirement | Defect | Test | Report | Route |' \
  "$la_command"
needs 'Test cell'           "$la_command" "$en"
needs '**Defects**'         "$ve"
needs '**Contract gaps**'   "$ve"
needs 'contract gap'        "$la_command"
needs '**Weak tests**'      "$ve"
needs 'Weak tests entry'    "$la_command"
needs '**Unverifiable**'    "$ve"
needs 'Unverifiable entry'  "$la_command"
needs '**Documentation**, **Surface**' "$ve"
needs 'Documentation findings' "$la_command"
needs '`open question:`'    "$cw" "$la_command"
needs '"revision run"'      "$ar" "$la_command"
needs '"approved deletion"' "$en" "$la_command"
needs '"kept test"'         "$en" "$la_command"
needs '`stops.md`'          "$la_command" "$la_readme"
needs '`run.md`'            "$la_command" "$la_readme"
needs '`## Baseline`'       "$la_command"
needs '`## Not done`'       "$la_command"
needs '`## Deleted benchmarks`' "$la_command"
needs '**Not done**'        "$en" "$pa" "$la_command"
needs '`Benchmarks with issues:`' "$pa" "$la_command"
# The analyst reports this stop in these words, and the
# orchestrator sorts an analyst's stop by them.
needs 'that there is nothing to measure' "$pa" "$la_command"
needs '`[Benchmark]`'       "$ar" "$en"
needs '`Input classes:`'    "$cw" "$la_readme"
for brief in ergonomics performance generality; do
  need "\`$brief\`" "$la_readme"
  if ! grep -qE "^ +$brief +— " "$la_command"; then
    echo "FAIL: brief '$brief' not assigned in $la_command"
    status=1
  fi
done

if [ "$status" -eq 0 ]; then
  echo "OK: personas consistent"
fi
exit "$status"
