#!/usr/bin/env bash
# Godot can log a script error yet return success, or stall on an assertion.
set -euo pipefail
cd "$(dirname "$0")"
if (( $# == 0 )); then
  set -- tests/*.gd
fi
work="$(mktemp -d)"
trap 'rm -rf -- "$work"' EXIT
failures=()
for suite in "$@"; do
  if [[ ! -f "$suite" ]]; then
    echo "Missing suite $suite" >&2
    exit 2
  fi
  echo "Running $suite"
  home="$(mktemp -d "$work/data.XXXXXXXX")"
  status=0
  XDG_DATA_HOME="$home" timeout --kill-after=10s "${TEST_TIMEOUT:-300s}" \
    ./run.sh --headless --script "$suite" >"$home/engine.log" 2>&1 || status=$?
  cat "$home/engine.log"
  if (( status != 0 )) || grep -Eq '(^|[[:space:]])(ERROR:|FAIL(ED)?([ :]|$))' "$home/engine.log"; then
    failures+=("$suite")
    echo "Failed $suite (exit $status)" >&2
  fi
done
if (( ${#failures[@]} )); then
  printf 'Failed suite %s\n' "${failures[@]}" >&2
  exit 1
fi
echo "Passed $# suites"
