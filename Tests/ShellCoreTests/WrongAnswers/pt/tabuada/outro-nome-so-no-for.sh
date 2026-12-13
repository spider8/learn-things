#!/bin/bash
# Imprime a tabuada de 1 até o número do argumento.
linha() {
  for (( j = 1; j <= $1; j++ )); do
    printf '%4d' $(( i * $2 ))
  done
  echo
}

n=${1:-3}
for (( i = 1; i <= n; i++ )); do
  linha "$n" "$i"
done
