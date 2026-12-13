#!/bin/bash
nota=$1
formato='^[0-9]+$'
if [[ ! $nota =~ $formato ]] || [[ $nota > 100 ]]; then
  echo "erro: a nota precisa ser um inteiro de 0 a 100" >&2
  exit 2
fi
if [[ $nota > 69 ]]; then
  echo "aprovado"
elif [[ $nota > 49 ]]; then
  echo "recuperação"
else
  echo "reprovado"
fi
