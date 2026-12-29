#!/bin/bash
trap 'rm -f parcial.txt' EXIT
for n in 1 2 3; do
  bash "passo$n.sh" >> parcial.txt
done
mv parcial.txt relatorio.txt
echo "pronto"
