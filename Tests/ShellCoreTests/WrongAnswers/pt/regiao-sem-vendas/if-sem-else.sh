#!/bin/bash
set -euo pipefail
n=0
# Para cada região dos argumentos, mostra quantas vendas ela teve em vendas.csv.
for regiao in "$@"; do
  if grep -q ",$regiao," vendas.csv; then
    n=$(grep -c ",$regiao," vendas.csv)
  fi
  echo "$regiao: $n"
done
