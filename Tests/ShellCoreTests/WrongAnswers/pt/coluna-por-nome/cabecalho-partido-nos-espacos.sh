#!/bin/bash
[ $# -ne 1 ] && { echo "uso: $0 coluna" >&2; exit 2; }
colunas=($(head -n 1 vendas.csv | tr , ' '))
for i in "${!colunas[@]}"; do
  if [ "${colunas[$i]}" = "$1" ]; then
    tail -n +2 vendas.csv | cut -d, -f$((i + 1))
    exit 0
  fi
done
echo "coluna não encontrada: $1" >&2
exit 1
