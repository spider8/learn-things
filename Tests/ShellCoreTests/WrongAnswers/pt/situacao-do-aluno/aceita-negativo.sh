#!/bin/bash
grade=$1
format='^-?[0-9]+$'
if [[ ! $grade =~ $format ]]; then
  echo "erro: a nota precisa ser um inteiro" >&2
  exit 2
fi
sign=${grade%%[0-9]*}
grade=$((${sign}10#${grade#-}))
if (( grade > 100 )); then
  echo "erro: a nota vai até 100" >&2
  exit 2
fi
if (( grade >= 70 )); then
  echo "aprovado"
elif (( grade >= 50 )); then
  echo "recuperação"
else
  echo "reprovado"
fi
