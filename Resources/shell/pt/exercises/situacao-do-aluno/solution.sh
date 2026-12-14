#!/bin/bash
nota=$1
formato='^[0-9]+$'
if [[ ! $nota =~ $formato ]] || (( 10#$nota > 100 )); then
  echo "erro: a nota precisa ser um inteiro de 0 a 100" >&2
  exit 2
fi
nota=$((10#$nota))
if (( nota >= 70 )); then
  echo "aprovado"
elif (( nota >= 50 )); then
  echo "recuperação"
else
  echo "reprovado"
fi
