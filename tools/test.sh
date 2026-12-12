#!/usr/bin/env bash
# Import, unit tests, QA scenarios (tests/scenarios, one process each, from a
# fixture), the scripted walkthrough of the whole slice (real physics), then the
# HTML report: build/qa/index.html (QA_OUT moves it; SCENARIOS="a b" runs only
# those). Fails on test failures and on any SCRIPT ERROR (GDScript does not
# abort on them); the report is written either way.
set -uo pipefail
cd "$(dirname "$0")/.."
godot="${GODOT:-godot}"
out=build/qa
if [[ -n "${QA_OUT:-}" ]]; then
  # A caller-supplied directory can contain unrelated data.
  mkdir -p -- "$QA_OUT" || exit 1
  out="$(mktemp -d -- "$QA_OUT/run.XXXXXXXX")" || exit 1
  echo "QA output: $out"
else
  mkdir -p "$out" || exit 1
  rm -f -- "$out"/scenario_*.json "$out"/{console.log,unit.json,walkthrough.json,index.html} || exit 1
fi
out="$(cd -- "$out" && pwd)" || exit 1
log="$out/console.log"
status=0

"$godot" --headless --path . --import >/dev/null 2>&1 || true
"$godot" --headless --path . -s res://tests/run_tests.gd -- --json="$out/unit.json" 2>&1 | tee -a "$log" || status=1
names=()
if [[ -n "${SCENARIOS:-}" ]]; then
  read -ra names <<<"$SCENARIOS"
else
  for file in tests/scenarios/*.gd; do
    names+=("$(basename "$file" .gd)")
  done
fi
(( ${#names[@]} > 0 )) || exit 1
printf '%s\n' "${names[@]}" > "$out/expected.txt" || exit 1
for name in "${names[@]}"; do
  [[ "$name" =~ ^[a-zA-Z0-9_]+$ ]] || exit 2
  "$godot" --headless --path . --fixed-fps 60 -- --qa="$name" --qa-out="$out" 2>&1 | tee -a "$log" || status=1
  grep -q '"status": "ok"' "$out/scenario_$name.json" || status=1
done
"$godot" --headless --path . --fixed-fps 60 -- --walkthrough --qa-out="$out" 2>&1 | tee -a "$log" || status=1
grep -q "WALKTHROUGH PASS" "$log" || status=1
test -s "$out/unit.json" || status=1
grep -q '"status": "ok"' "$out/walkthrough.json" || status=1
if grep -qE 'SCRIPT ERROR|Parse Error' "$log"; then
  echo "script errors in Godot output" >&2
  status=1
fi
python3 tools/qa_report.py "$out" || true
exit $status
