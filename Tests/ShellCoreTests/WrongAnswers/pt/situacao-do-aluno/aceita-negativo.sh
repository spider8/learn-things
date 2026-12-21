#!/bin/bash
nota=$1
formato='^-?[0-9]+$'
if [[ ! $nota =~ $formato ]]; then
  echo "erro: a nota precisa ser um inteiro" >&2
  exit 2
fi
sinal=${nota%%[0-9]*}
nota=$((${sinal}10#${nota#-}))
if (( nota > 100 )); then
  echo "erro: a nota vai até 100" >&2
  exit 2
fi
if (( nota >= 70 )); then
  echo "aprovado"
elif (( nota >= 50 )); then
  echo "recuperação"
else
  echo "reprovado"
fi
