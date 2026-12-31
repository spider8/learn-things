#!/bin/bash
grade=$1
format='^[0-9]+$'
if [[ ! $grade =~ $format ]] || [[ $grade > 100 ]]; then
  echo "erro: a nota precisa ser um inteiro de 0 a 100" >&2
  exit 2
fi
if [[ $grade > 69 ]]; then
  echo "aprovado"
elif [[ $grade > 49 ]]; then
  echo "recuperação"
else
  echo "reprovado"
fi
