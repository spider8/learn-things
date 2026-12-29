#!/bin/bash
falhas=0
for comando in "$@"; do
  bash -c "$comando" &
done
wait $! || falhas=$((falhas + 1))
echo "falharam: $falhas"
[ "$falhas" -eq 0 ]
