#!/bin/bash
if [ $# -ne 2 ]; then
  echo "uso: $0 de para" >&2
  exit 2
fi
de=$1
para=$2
achou=0
falhou=0
for arquivo in *."$de"; do
  [ -f "$arquivo" ] || continue
  achou=1
  novo="${arquivo%.*}.$para"
  if [ -e "$novo" ]; then
    echo "$novo já existe" >&2
    falhou=1
  elif mv -- "$arquivo" "$novo"; then
    printf "$arquivo -> $novo""\n"
  else
    falhou=1
  fi
done
if [ "$achou" -eq 0 ]; then
  echo "nenhum arquivo .$de" >&2
  exit 1
fi
exit "$falhou"
