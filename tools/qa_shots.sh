#!/usr/bin/env bash
# QA scenarios with the real renderer (Forward+, lavapipe under Xvfb without a
# GPU), so the frames their shot() takes land in the report next to the steps.
#   tools/qa_shots.sh OUT_DIR [scenario ...]     (all of them by default)
#   RES=1280x800 tools/qa_shots.sh OUT_DIR       (another window: Steam Deck)
#   SHARD=2/6 tools/qa_shots.sh OUT_DIR          (one shard of six: CI runs six
#                                                 in parallel, split by cost)
#   PLAN=1 SHARD=2/6 tools/qa_shots.sh OUT_DIR   (just print the shard's names)
#   QA_NO_REPORT=1 tools/qa_shots.sh OUT_DIR     (no index.html here: CI builds
#                                                 one report from all the shards)
# Writes scenario_<name>.json and shots/ into OUT_DIR and rebuilds its
# index.html, so it can run over a folder tools/test.sh already filled.
set -uo pipefail
cd "$(dirname "$0")/.."
# checked here, not inside $(...): there a failed ${1:?} ends only the subshell,
# and without set -e the run went on with an empty path into the repo root
if [[ -z "${1:-}" ]]; then
  echo "usage: tools/qa_shots.sh OUT_DIR [scenario ...]" >&2
  exit 2
fi
out="$(realpath -m -- "$1")" || exit 1
shift
godot="${GODOT:-godot}"
res="${RES:-1920x1080}"
mkdir -p "$out" || exit 1
names=("$@")
if [[ ${#names[@]} -eq 0 ]]; then
  mapfile -t names < <(ls tests/scenarios/*.gd | xargs -n1 basename | sed 's/\.gd$//')
fi
# Seconds each scenario took on CI's software renderer (the main run of
# 2026-12-15). Splitting by name order dealt three shards 401, 685 and 873 s and
# the slowest one held the job for 17 minutes; the greedy longest-first split by
# these numbers evens the shards out - for any n, since the cost of each pick is
# known before the run. A scenario not in the list counts as 30 s.
costs="captions:30 crossroads:175 errands_echo:56 expedition:109 finale:65
fisher_hook:56 grain_quay:50 kurgan:81 lane_watchman:145 market_day:19
mint_coin:23 morning_on_the_hill:44 music_cues:25 night_town:126 odd_jobs:32
pad_journal:28 rain_town:15 remembered:10 sage_cave:58 save_resume:5
ship_arrival:287 shower:13 steppe_wind:27 storm:133 storm_harbour:35
street_day:80 striker_talk:56 town_rhythm:34 town_talk:88 wall_watch_relay:54"
unknown_cost=30
scenario_cost() {
  local pair
  for pair in $costs; do
    if [[ "${pair%%:*}" == "$1" ]]; then printf '%s' "${pair#*:}"; return; fi
  done
  printf '%s' "$unknown_cost"
}
# one shard of them, balanced by cost: longest first, each scenario goes to the
# shard with the least work so far (ties to the lower shard number)
if [[ -n "${SHARD:-}" ]]; then
  k="${SHARD%/*}"; n="${SHARD#*/}"
  if [[ ! "$k" =~ ^[0-9]+$ || ! "$n" =~ ^[0-9]+$ || "$k" -lt 1 || "$k" -gt "$n" ]]; then
    echo "bad SHARD: $SHARD (want k/n with 1 <= k <= n)" >&2
    exit 2
  fi
  picked=()
  loads=()
  for ((j = 0; j < n; j++)); do loads[j]=0; done
  while read -r cost name; do
    best=0
    for ((j = 1; j < n; j++)); do
      if (( loads[j] < loads[best] )); then best=$j; fi
    done
    loads[best]=$(( loads[best] + cost ))
    if (( best == k - 1 )); then picked+=("$name"); fi
  done < <(for nm in "${names[@]}"; do printf '%s %s\n' "$(scenario_cost "$nm")" "$nm"; done | sort -k1,1nr -k2,2)
  names=("${picked[@]}")
  echo "shard $k/$n: ${#names[@]} scenarios"
fi
if [[ -n "${PLAN:-}" ]]; then
  printf '%s\n' "${names[@]}"
  exit 0
fi
if [[ -z "${DISPLAY:-}" ]]; then
  icd="$(compgen -G '/usr/share/vulkan/icd.d/lvp_icd*.json' | head -n1 || true)"
  export VK_ICD_FILENAMES="${VK_ICD_FILENAMES:-$icd}"
  wrap=(xvfb-run -a -s "-screen 0 ${res}x24")
else
  wrap=()
fi
status=0
for name in "${names[@]}"; do
  [[ "$name" =~ ^[a-zA-Z0-9_]+$ ]] || exit 2
  # CI starts with the headless report. Only this render may satisfy this check.
  rm -f -- "$out/scenario_$name.json" || exit 1
  # 15 frames a second of game time (every figure animates at 15 anyway): a
  # quarter of the frames to draw on a software renderer; every clock in the
  # game runs on delta and physics still steps at 60, so nothing else changes
  "${wrap[@]}" "$godot" --path . --rendering-driver vulkan --resolution "$res" --fixed-fps 15 \
    -- --qa="$name" --qa-out="$out" 2>&1 | grep -E --line-buffered '^qa |FAIL|SCENARIO|SCRIPT ERROR' || status=1
  grep -q '"status": "ok"' "$out/scenario_$name.json" 2>/dev/null || status=1
done
if [[ -z "${QA_NO_REPORT:-}" ]]; then
  python3 tools/qa_report.py "$out" || true
fi
exit $status
