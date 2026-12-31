#!/bin/bash
# Mostra quantos itens foram vendidos na região do argumento.
region_total() {
  echo "somando as vendas de $1..." >&2
  local region quantity total=0
  while IFS=, read -r _ region _ quantity _; do
    if [[ "$region" == *"$1" ]]; then
      total=$((total + quantity))
    fi
  done < sales.csv
  echo "$total"
}

total=$(region_total "$1")
echo "$1: $total itens"
