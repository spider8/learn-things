#!/bin/bash
if [ $# -eq 0 ]; then
  echo "uso: $0 chave" >&2
  exit 2
fi
grep "$1" servidor.conf | cut -d= -f2
