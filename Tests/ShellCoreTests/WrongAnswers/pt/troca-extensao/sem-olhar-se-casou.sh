#!/bin/bash
if [ $# -ne 2 ]; then
  echo "uso: $0 de para" >&2
  exit 2
fi
de=$1
para=$2
achou=0
for arquivo in *."$de"; do
  novo="${arquivo%.*}.$para"
  mv "$arquivo" "$novo"
  echo "$arquivo -> $novo"
  achou=1
done
