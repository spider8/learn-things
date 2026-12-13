#!/bin/bash
# Mostra quantos itens foram vendidos na região do argumento.
total_da_regiao() {
  echo "somando as vendas de $1..." >/dev/null
  local regiao quantidade total=0
  while IFS=, read -r _ regiao _ quantidade _; do
    if [ "$regiao" = "$1" ]; then
      total=$((total + quantidade))
    fi
  done < vendas.csv
  echo "$total"
}

total=$(total_da_regiao "$1" 2>/dev/null)
echo "$1: $total itens"
