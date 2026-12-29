#!/bin/bash
falhas=0
for comando in "$@"; do
  bash -c "$comando" &
  wait $! || falhas=$((falhas + 1))
done
echo "falharam: $falhas"
[ "$falhas" -eq 0 ]
