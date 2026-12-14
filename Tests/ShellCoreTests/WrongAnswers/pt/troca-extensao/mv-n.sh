#!/bin/bash
if [ $# -ne 2 ]; then
  echo "uso: $0 de para" >&2
  exit 2
fi
de=$1
para=$2
achou=0
for arquivo in *."$de"; do
  [ -f "$arquivo" ] || continue
  novo="${arquivo%.*}.$para"
  mv -n "$arquivo" "$novo"
  echo "$arquivo -> $novo"
  achou=1
done
if [ "$achou" -eq 0 ]; then
  echo "nenhum arquivo .$de" >&2
  exit 1
fi
