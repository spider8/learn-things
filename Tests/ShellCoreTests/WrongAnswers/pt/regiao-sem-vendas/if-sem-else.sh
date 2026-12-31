#!/bin/bash
set -euo pipefail
n=0
# Para cada região dos argumentos, mostra quantas vendas ela teve em sales.csv.
for region in "$@"; do
  if grep -q ",$region," sales.csv; then
    n=$(grep -c ",$region," sales.csv)
  fi
  echo "$region: $n"
done
