#!/bin/bash
set -euo pipefail
# Para cada região dos argumentos, mostra quantas vendas ela teve em vendas.csv.
for regiao in "$@"; do
  n=$(grep -c ",$regiao," vendas.csv || echo 0)
  echo "$regiao: $n"
done
