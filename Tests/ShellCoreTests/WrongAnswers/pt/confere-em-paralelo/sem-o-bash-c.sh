#!/bin/bash
pids=()
falhas=0
for comando in "$@"; do
  $comando &
  pids+=($!)
done
for pid in "${pids[@]}"; do
  wait "$pid" || falhas=$((falhas + 1))
done
echo "falharam: $falhas"
[ "$falhas" -eq 0 ]
