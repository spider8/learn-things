#!/bin/bash
# Imprime o nome de cada caminho, sem a pasta e sem a última extensão.
for caminho in "$@"; do
  nome=${caminho##*/}
  printf "${nome%.*}""\n"
done
