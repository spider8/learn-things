#!/bin/bash
grade=$1
if [ "$grade" -ge 70 ]; then
  echo "aprovado"
elif [ "$grade" -ge 50 ]; then
  echo "recuperação"
else
  echo "reprovado"
fi
