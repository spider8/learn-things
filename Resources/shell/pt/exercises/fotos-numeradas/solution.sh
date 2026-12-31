#!/bin/bash
# Imprime os nomes photo01.jpg, photo02.jpg... até o número do argumento (3, se não vier nenhum).
n=${1:-3}
for (( i = 1; i <= n; i++ )); do
  printf 'photo%02d.jpg\n' "$i"
done
