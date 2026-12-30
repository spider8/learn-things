#!/bin/bash
linhas=10
titulo=0
while [ $# -gt 0 ]; do
  case $1 in
    -n)
      if [ $# -lt 2 ]; then echo "uso: cabeca-com-opcoes.sh [-n linhas] [-v] arquivo..." >&2; exit 2; fi
      linhas=$2
      shift 2 ;;
    -v) titulo=1; shift ;;
    --) shift; break ;;
    -*) echo "uso: cabeca-com-opcoes.sh [-n linhas] [-v] arquivo..." >&2; exit 2 ;;
    *) break ;;
  esac
done
for arquivo in "$@"; do
  if [ "$titulo" -eq 1 ]; then printf "== $arquivo""\n"; fi
  head -n "$linhas" -- "$arquivo"
done
