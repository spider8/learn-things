#!/bin/bash
# Diz o que é o caminho recebido: pasta, arquivo, arquivo vazio ou nada.
path=$1
if [ -d '$path' ]; then
  echo "pasta"
elif [ -s '$path' ]; then
  echo "arquivo"
elif [ -f '$path' ]; then
  echo "arquivo vazio"
else
  echo "não existe" >&2
  exit 1
fi
