#!/bin/bash
if [ $# -ne 1 ]; then
  echo "uso: $0 coluna" >&2
  exit 2
fi
IFS=, read -r -a colunas < vendas.csv
for i in "${!colunas[@]}"; do
  if [ "${colunas[$i]}" = "$1" ]; then
    cut -d, -f$((i + 1)) vendas.csv
    exit 0
  fi
done
echo "coluna não encontrada: $1" >&2
exit 1
