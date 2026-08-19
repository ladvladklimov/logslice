#!/usr/bin/env bash
# shellcheck shell=bash
# Shared helpers for bin/logslice: usage text, config loading, awk filter.

logslice_usage() {
  cat <<'USAGE'
usage: logslice --from TIMESTAMP [--to TIMESTAMP] [options] [FILE...]

  --from TS      keep lines at or after TS (YYYY-MM-DDTHH:MM:SS)
  --to TS        keep lines at or before TS
  --field N      whitespace field holding the timestamp (default 1)
  --grep REGEX   keep lines matching REGEX
  --invert       invert the --grep decision
  --max N        stop after N matching lines (0 means unlimited)
  --out FILE     write matches to FILE instead of stdout
  --stats        print match counters to stderr
  --config=FILE  read defaults from FILE (default: config/logslice.json)
  -h, --help     show this help

Files are read in order; with no FILE arguments the filter reads stdin.
Exit codes: 0 matched, 1 nothing matched, 2 usage or input error.
USAGE
}

valid_stamp() {
  case $1 in
    [0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]T[0-9][0-9]:[0-9][0-9]:[0-9][0-9])
      return 0
      ;;
  esac
  return 1
}

load_config() {
  local file=$1
  local key value pairs
  if [ ! -r "$file" ]; then
    return 1
  fi
  if ! command -v python3 >/dev/null 2>&1; then
    return 0
  fi
  pairs=$(python3 - "$file" <<'PY'
import json
import sys

try:
    with open(sys.argv[1], encoding="utf-8") as handle:
        data = json.load(handle)
except (OSError, ValueError):
    sys.exit(1)

if not isinstance(data, dict):
    sys.exit(1)

for key in ("field", "max_lines"):
    value = data.get(key)
    if isinstance(value, int) and not isinstance(value, bool):
        print("%s=%d" % (key, value))
PY
  ) || return 0
  while IFS='=' read -r key value; do
    case $key in
      field) CONFIG_FIELD=$value ;;
      max_lines) CONFIG_MAX_LINES=$value ;;
    esac
  done <<< "$pairs"
}

logslice_filter() {
  local from=$1 to=$2 field=$3 pattern=$4 invert=$5 max_lines=$6 stats=$7
  shift 7
  awk -v from="$from" -v to="$to" -v field="$field" -v pattern="$pattern" \
    -v invert="$invert" -v max_lines="$max_lines" -v stats="$stats" \
    "$LOGS_SLICE_AWK" "$@"
}

LOGS_SLICE_AWK='
BEGIN {
  matched = 0
  total = 0
  bytes = 0
}
{
  total++
  ts = $field
  if (ts == "") {
    next
  }
  if (from != "" && ts < from) {
    next
  }
  if (to != "" && ts > to) {
    next
  }
  if (pattern != "") {
    hit = ($0 ~ pattern) ? 1 : 0
    if (invert == 1) {
      hit = 1 - hit
    }
    if (hit == 0) {
      next
    }
  }
  if (max_lines > 0 && matched >= max_lines) {
    next
  }
  matched++
  bytes += length($0) + 1
  print
}
END {
  if (stats == 1) {
    printf "logslice: matched=%d total=%d bytes=%d\n", matched, total, bytes > "/dev/stderr"
  }
  if (matched == 0) {
    exit 1
  }
}
'
