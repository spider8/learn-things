#!/bin/bash
nota=$1
if [ "$nota" -ge 70 ]; then
  echo "aprovado"
elif [ "$nota" -ge 50 ]; then
  echo "recuperação"
else
  echo "reprovado"
fi
