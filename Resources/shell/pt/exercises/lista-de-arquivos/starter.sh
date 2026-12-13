#!/bin/bash
# Mostra quantos arquivos .txt da pasta citam a palavra do argumento, e quais são.
encontrados=""
for arquivo in *.txt; do
  if grep -q "$1" "$arquivo"; then
    encontrados="$encontrados $arquivo"
  fi
done
n=0
for arquivo in $encontrados; do
  n=$((n + 1))
done
echo "encontrados: $n"
for arquivo in $encontrados; do
  echo "  $arquivo"
done
