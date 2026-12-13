#!/bin/bash
# Mostra quantos arquivos .txt da pasta citam a palavra do argumento, e quais são.
encontrados=()
for arquivo in *.txt; do
  if grep -q "$1" "$arquivo"; then
    encontrados+=("$arquivo")
  fi
done
echo "encontrados: ${#encontrados[@]}"
for arquivo in "${encontrados[@]}"; do
  echo "  $arquivo"
done
