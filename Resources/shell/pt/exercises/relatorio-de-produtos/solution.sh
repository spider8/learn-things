#!/bin/bash
# Unidades e faturamento de cada produto, do maior faturamento para o menor.
awk -F, 'NR > 1 { u[$3] += $4; r[$3] += $4 * $5 } END { for (p in u) printf "%s %d %.2f\n", p, u[p], r[p] }' "$1" |
  sort -k3,3nr -k1,1
