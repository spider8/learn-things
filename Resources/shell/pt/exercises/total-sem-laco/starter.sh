#!/bin/bash
# Soma quantidade vezes preço de todas as vendas do CSV.
total=0
{
  read -r header
  while IFS=, read -r date region product quantity price; do
    total=$(echo "$total + $quantity * $price" | bc)
  done
} < "$1"
printf 'total: %.2f\n' "$total"
