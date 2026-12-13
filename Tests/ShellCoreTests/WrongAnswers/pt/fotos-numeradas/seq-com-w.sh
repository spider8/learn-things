#!/bin/bash
# Imprime os nomes foto01.jpg, foto02.jpg... até o número do argumento (3, se não vier nenhum).
n=${1:-3}
for i in $(seq -w 1 "$n"); do
  printf 'foto%s.jpg\n' "$i"
done
