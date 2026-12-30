#!/bin/bash
set -euo pipefail
# Para cada região dos argumentos, mostra quantas vendas ela teve em vendas.csv.
for regiao in "$@"; do
  n=$(grep -i -c ",$regiao," vendas.csv) || [ $? -eq 1 ]
  echo "$regiao: $n"
done
