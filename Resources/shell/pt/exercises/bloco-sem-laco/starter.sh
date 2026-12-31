#!/bin/bash
# Imprime o bloco do banco de dados: da linha "# Banco de dados" até a
# primeira linha vazia depois dela.
inside=0
while IFS= read -r line; do
  if [ "$line" = "# Banco de dados" ]; then
    inside=1
  fi
  if [ "$inside" -eq 1 ]; then
    printf '%s\n' "$line"
    if [ -z "$line" ]; then
      inside=0
    fi
  fi
done < "$1"
