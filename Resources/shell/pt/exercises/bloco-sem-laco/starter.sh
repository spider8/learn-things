#!/bin/bash
# Imprime o bloco do banco de dados: da linha "# Banco de dados" até a
# primeira linha vazia depois dela.
dentro=0
while IFS= read -r linha; do
  if [ "$linha" = "# Banco de dados" ]; then
    dentro=1
  fi
  if [ "$dentro" -eq 1 ]; then
    printf '%s\n' "$linha"
    if [ -z "$linha" ]; then
      dentro=0
    fi
  fi
done < "$1"
