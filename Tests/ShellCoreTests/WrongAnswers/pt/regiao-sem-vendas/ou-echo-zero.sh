#!/bin/bash
set -euo pipefail
# Para cada região dos argumentos, mostra quantas vendas ela teve em sales.csv.
for region in "$@"; do
  n=$(grep -c ",$region," sales.csv || echo 0)
  echo "$region: $n"
done
