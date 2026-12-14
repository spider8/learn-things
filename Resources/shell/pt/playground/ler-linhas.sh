#!/bin/bash
# Cada linha escrita em Entrada chega aqui, uma por volta do laço.
n=0
while IFS= read -r linha; do
  n=$((n + 1))
  printf '%2d: %s\n' "$n" "$linha"
done
echo "$n linhas"
