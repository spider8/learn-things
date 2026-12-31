#!/bin/bash
lines=10
title=0
while [ $# -gt 0 ]; do
  case $1 in
    -n)
      if [ $# -lt 2 ]; then echo "uso: head-with-options.sh [-n linhas] [-v] arquivo..." >&2; exit 2; fi
      lines=$2
      shift 2 ;;
    -v) title=1; shift ;;
    --) shift; break ;;
    -*) echo "uso: head-with-options.sh [-n linhas] [-v] arquivo..." >&2; exit 2 ;;
    *) break ;;
  esac
done
for file in "$@"; do
  if [ "$title" -eq 1 ]; then printf "== $file""\n"; fi
  head -n "$lines" -- "$file"
done
