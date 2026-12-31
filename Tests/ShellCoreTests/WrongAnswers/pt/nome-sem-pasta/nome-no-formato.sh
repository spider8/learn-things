#!/bin/bash
# Imprime o nome de cada caminho, sem a pasta e sem a última extensão.
for path in "$@"; do
  name=${path##*/}
  printf "${name%.*}""\n"
done
