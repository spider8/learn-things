#!/bin/bash
# Imprime os nomes foto01.jpg, foto02.jpg... até o número do argumento (3, se não vier nenhum).
n=${1:-3}
for (( i = 1; i <= n; i++ )); do
  printf 'foto%02d.jpg\n' "$i"
done
