#!/bin/bash
pids=""
failures=0
for command in "$@"; do
  bash -c "$command" &
  pids="$pids $!"
done
for pid in $pids; do
  wait "$pid" || failures=$((failures + 1))
done
echo "failed: $failures"
[ "$failures" -eq 0 ]
