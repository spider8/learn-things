#!/bin/bash
failures=0
for command in "$@"; do
  bash -c "$command" &
  wait $! || failures=$((failures + 1))
done
echo "falharam: $failures"
[ "$failures" -eq 0 ]
