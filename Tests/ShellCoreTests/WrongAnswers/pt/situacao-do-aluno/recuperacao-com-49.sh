#!/bin/bash
grade=$1
# No máximo três algarismos depois dos zeros: um número grande demais dá a volta na conta.
format='^0*[0-9]{1,3}$'
if [[ ! $grade =~ $format ]] || (( 10#$grade > 100 )); then
  echo "erro: a nota precisa ser um inteiro de 0 a 100" >&2
  exit 2
fi
grade=$((10#$grade))
if (( grade >= 70 )); then
  echo "aprovado"
elif (( grade >= 49 )); then
  echo "recuperação"
else
  echo "reprovado"
fi
