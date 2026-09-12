#!/usr/bin/env bash
# shellcheck shell=bash
# Test harness for bin/logslice. Needs bash, awk, and coreutils only.
set -u

ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
LOGS="$ROOT/bin/logslice"
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT

PASS=0
FAIL=0

check() {
  local name=$1 want=$2 got=$3
  if [ "$want" = "$got" ]; then
    PASS=$((PASS + 1))
  else
    FAIL=$((FAIL + 1))
    printf 'not ok: %s\n  want: %s\n  got:  %s\n' "$name" "$want" "$got" >&2
  fi
}

note() {
  PASS=$((PASS + 1))
}

flag_fail() {
  FAIL=$((FAIL + 1))
  printf 'not ok: %s\n' "$1" >&2
}

cat > "$TMP/app.log" <<'LOG'
2024-05-01T08:00:00 boot ok
2024-05-01T12:30:00 cache warm
2024-05-02T03:15:00 disk check
2024-05-02T19:45:00 rotate done
LOG

cat > "$TMP/tagged.log" <<'LOG'
INFO 2024-05-01T09:00:00 started
WARN 2024-05-01T09:30:00 retry
ERROR 2024-05-01T10:00:00 failed
LOG

cat > "$TMP/cfg.json" <<'JSON'
{
  "field": 2,
  "max_lines": 2
}
JSON

out=$("$LOGS" --from 2024-05-01T12:00:00 --to 2024-05-02T12:00:00 "$TMP/app.log")
check "window keeps two lines" "2024-05-01T12:30:00 cache warm
2024-05-02T03:15:00 disk check" "$out"

out=$("$LOGS" --from 2024-05-01T00:00:00 --grep 'disk' "$TMP/app.log")
check "grep keeps one line" "2024-05-02T03:15:00 disk check" "$out"

out=$("$LOGS" --from 2024-05-01T00:00:00 --grep 'disk' --invert "$TMP/app.log" | wc -l | tr -d ' ')
check "invert keeps three lines" "3" "$out"

out=$("$LOGS" --from 2024-05-01T00:00:00 --max 1 "$TMP/app.log")
check "max caps output" "2024-05-01T08:00:00 boot ok" "$out"

out=$("$LOGS" --from 2024-05-01T00:00:00 --field 2 "$TMP/tagged.log" | wc -l | tr -d ' ')
check "field selects the stamp" "3" "$out"

out=$("$LOGS" --config="$TMP/cfg.json" --from 2024-05-01T00:00:00 "$TMP/tagged.log" | wc -l | tr -d ' ')
check "config supplies field and cap" "2" "$out"

out=$("$LOGS" --from 2024-05-02T00:00:00 < "$TMP/app.log" | wc -l | tr -d ' ')
check "reads stdin when no file given" "2" "$out"

"$LOGS" --from 2024-05-01T00:00:00 --out "$TMP/out.log" "$TMP/app.log"
check "out file gets every match" "4" "$(wc -l < "$TMP/out.log" | tr -d ' ')"

stats=$("$LOGS" --from 2024-05-01T00:00:00 --stats "$TMP/app.log" 2>&1 >/dev/null)
case $stats in
  *matched=4*) note ;;
  *) flag_fail "stats counters ($stats)" ;;
esac

"$LOGS" --from 2030-01-01T00:00:00 "$TMP/app.log" >/dev/null 2>&1
check "empty window exits 1" "1" "$?"

"$LOGS" --from 2024-05-01T00:00:00 "$TMP/missing.log" >/dev/null 2>&1
check "missing file exits 2" "2" "$?"

"$LOGS" --from 01-05-2024 >/dev/null 2>&1
check "bad timestamp exits 2" "2" "$?"

"$LOGS" --help >/dev/null 2>&1
check "help exits 0" "0" "$?"

printf '%d passed, %d failed\n' "$PASS" "$FAIL"
[ "$FAIL" -eq 0 ]
