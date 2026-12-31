#!/bin/bash
# Mostra quantos arquivos .txt da pasta citam a palavra do argumento, e quais são.
found=""
for file in *.txt; do
  if grep -q "$1" "$file"; then
    found="$found $file"
  fi
done
n=0
for file in $found; do
  n=$((n + 1))
done
echo "encontrados: $n"
for file in $found; do
  echo "  $file"
done
