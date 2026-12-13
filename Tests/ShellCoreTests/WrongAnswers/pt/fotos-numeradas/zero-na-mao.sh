#!/bin/bash
# Imprime os nomes foto01.jpg, foto02.jpg... até o número do argumento (3, se não vier nenhum).
n=${1:-3}
for (( i = 1; i <= n; i++ )); do
  echo "foto0$i.jpg"
done
