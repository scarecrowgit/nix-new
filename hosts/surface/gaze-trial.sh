#!/usr/bin/env bash
# The Gaze trial (README, "Проба Gaze"): `gaze test` several times in one place, with the
# result and the time of every attempt. Each attempt is also appended to
# ~/.local/state/gaze-trial.tsv (time, mode, place, result, ms), so the modes and places
# can be compared afterwards. Goes away with the trial.
#
#   hosts/surface/gaze-trial.sh <place> [attempts]    desk, window, dark, bed ... (10)
#   hosts/surface/gaze-trial.sh --summary             ok / attempts and the median time
#
# For a fake (a photo on a phone, a printout) name the place `spoof-phone`, `spoof-print`:
# there every `ok` is a failure of Gaze.
set -u

log="${XDG_STATE_HOME:-$HOME/.local/state}/gaze-trial.tsv"

# What /etc/gaze/config.toml asks for now, as the daemon reads it.
current_mode() {
  local rgb level policy
  level=$(gaze config get security.level 2>/dev/null) || level='?'
  if ! rgb=$(gaze config get cameras.rgb 2>/dev/null); then
    rgb='?'
  fi
  case "$rgb" in
    '' | '[]') echo "ir-only/$level" ;;
    *)
      if [ "$level" = custom ]; then
        policy=$(gaze config get security.hybrid_policy 2>/dev/null) || policy=default
        echo "both/custom-$policy"
      else
        echo "both/$level"
      fi
      ;;
  esac
}

summary() {
  if [ ! -s "$log" ]; then
    echo "nothing recorded yet: $log"
    return
  fi
  printf '%-24s %-14s %-7s %s\n' mode place ok median
  cut -f2,3 "$log" | sort -u | while IFS=$'\t' read -r m p; do
    total=$(awk -F'\t' -v m="$m" -v p="$p" '$2 == m && $3 == p' "$log" | wc -l)
    mapfile -t ms < <(awk -F'\t' -v m="$m" -v p="$p" '$2 == m && $3 == p && $4 == "ok" { print $5 }' "$log" | sort -n)
    median=-
    if [ "${#ms[@]}" -gt 0 ]; then
      median="${ms[$(((${#ms[@]} - 1) / 2))]} ms"
    fi
    printf '%-24s %-14s %-7s %s\n' "$m" "$p" "${#ms[@]}/$total" "$median"
  done
}

case "${1:-}" in
  --summary)
    summary
    exit 0
    ;;
  '' | -*)
    echo "usage: $0 <place> [attempts]   |   $0 --summary" >&2
    exit 2
    ;;
esac

place=$1
attempts=${2:-10}
mode=$(current_mode)
mkdir -p "$(dirname "$log")"

echo "mode $mode, place $place, $attempts attempts: sit as you usually do"
for i in $(seq "$attempts"); do
  start=$(date +%s%N)
  if gaze test --silent; then
    result=ok
  else
    result=FAIL
  fi
  ms=$((($(date +%s%N) - start) / 1000000))
  printf '%2d  %-4s %5d ms\n' "$i" "$result" "$ms"
  printf '%s\t%s\t%s\t%s\t%s\n' "$(date -Is)" "$mode" "$place" "$result" "$ms" >>"$log"
  sleep "${GAZE_TRIAL_PAUSE:-2}"
done
echo
summary
