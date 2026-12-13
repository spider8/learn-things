#!/bin/bash
# Soma quantidade vezes preço de todas as vendas do CSV.
awk -F, 'NR > 1 { total += $4 * $5 } END { printf "total: %.2f\n", total }' "$1"
