#!/bin/bash
# Prints the names photo01.jpg, photo02.jpg... up to the number in the argument (3 if none is given).
n=${1:-3}
for (( i = 1; i <= n; i++ )); do
  printf 'photo%02d.jpg\n' "$i"
done
