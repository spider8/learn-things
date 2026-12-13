#!/bin/bash
# Prints the times table from 1 up to the number in the argument.
row() {
  for (( j = 1; j <= $1; j++ )); do
    printf '%4d' $(( i * $2 ))
  done
  echo
}

n=${1:-3}
for (( i = 1; i <= n; i++ )); do
  row "$n" "$i"
done
