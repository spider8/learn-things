#!/bin/bash
[ $# -ne 2 ] && { echo "uso: $0 de para" >&2; exit 2; }
achou=0
falhou=0
for f in *."$1"; do
  [ -e "$f" ] && achou=1
  [ -f "$f" ] || continue
  novo="${f%.*}.$2"
  if [ -e "$novo" ]; then
    echo "$novo já existe" >&2
    falhou=1
  elif mv -- "$f" "$novo"; then
    echo "$f -> $novo"
  else
    falhou=1
  fi
done
[ $achou -eq 0 ] && { echo "nenhum arquivo .$1" >&2; exit 1; }
exit $falhou
