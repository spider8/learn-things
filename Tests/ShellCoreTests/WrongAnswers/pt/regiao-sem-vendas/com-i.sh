#!/bin/bash
set -euo pipefail
# Para cada região dos argumentos, mostra quantas vendas ela teve em sales.csv.
for region in "$@"; do
  n=$(grep -i -c ",$region," sales.csv) || [ $? -eq 1 ]
  echo "$region: $n"
done
