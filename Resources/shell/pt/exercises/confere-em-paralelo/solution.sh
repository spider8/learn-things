#!/bin/bash
pids=""
falhas=0
for comando in "$@"; do
  bash -c "$comando" &
  pids="$pids $!"
done
for pid in $pids; do
  wait "$pid" || falhas=$((falhas + 1))
done
echo "falharam: $falhas"
[ "$falhas" -eq 0 ]
