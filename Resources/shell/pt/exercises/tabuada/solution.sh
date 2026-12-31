#!/bin/bash
# Imprime a tabuada de 1 até o número do argumento.
row() {
  local i
  for (( i = 1; i <= $1; i++ )); do
    printf '%4d' $(( i * $2 ))
  done
  echo
}

n=${1:-3}
for (( i = 1; i <= n; i++ )); do
  row "$n" "$i"
done
