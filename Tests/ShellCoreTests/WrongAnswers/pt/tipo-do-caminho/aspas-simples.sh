#!/bin/bash
# Diz o que é o caminho recebido: pasta, arquivo, arquivo vazio ou nada.
caminho=$1
if [ -d '$caminho' ]; then
  echo "pasta"
elif [ -s '$caminho' ]; then
  echo "arquivo"
elif [ -f '$caminho' ]; then
  echo "arquivo vazio"
else
  echo "não existe" >&2
  exit 1
fi
