#!/bin/bash
# Imprime o nome de cada caminho, sem a pasta e sem a última extensão.
for path in "$@"; do
  name=$(basename "$path")
  echo "$name" | sed 's/\.[^.]*$//'
done
