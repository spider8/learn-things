#!/bin/bash
# Prints the names photo01.jpg, photo02.jpg... up to the number in the argument (3 if none is given).
n=${1:-3}
for i in $(seq -w 1 "$n"); do
  printf 'photo%s.jpg\n' "$i"
done
