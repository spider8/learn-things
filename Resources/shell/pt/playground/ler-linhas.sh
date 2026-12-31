#!/bin/bash
# Cada linha escrita em Entrada chega aqui, uma por volta do laço.
n=0
while IFS= read -r line; do
  n=$((n + 1))
  printf '%2d: %s\n' "$n" "$line"
done
echo "$n linhas"
