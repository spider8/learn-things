#!/bin/bash
failures=0
for command in "$@"; do
  bash -c "$command" &
done
wait $! || failures=$((failures + 1))
echo "falharam: $failures"
[ "$failures" -eq 0 ]
