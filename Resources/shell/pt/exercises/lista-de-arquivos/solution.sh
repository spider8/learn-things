#!/bin/bash
# Mostra quantos arquivos .txt da pasta citam a palavra do argumento, e quais são.
found=()
for file in *.txt; do
  if grep -q "$1" "$file"; then
    found+=("$file")
  fi
done
echo "encontrados: ${#found[@]}"
for file in "${found[@]}"; do
  echo "  $file"
done
