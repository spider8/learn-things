#!/bin/bash
# Soma quantidade vezes preço de todas as vendas do CSV.
total=0
{
  read -r cabecalho
  while IFS=, read -r data regiao produto quantidade preco; do
    total=$(echo "$total + $quantidade * $preco" | bc)
  done
} < "$1"
printf 'total: %.2f\n' "$total"
