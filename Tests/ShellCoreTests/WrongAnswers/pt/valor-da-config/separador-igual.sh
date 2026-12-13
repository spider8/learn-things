#!/bin/bash
if [ $# -eq 0 ]; then
  echo "uso: $0 chave" >&2
  exit 2
fi
while IFS='=' read -r chave valor; do
  case $chave in
    '#'* | '') continue ;;
  esac
  if [ "$chave" = "$1" ]; then
    echo "$valor"
    exit 0
  fi
done < servidor.conf
echo "chave não encontrada: $1" >&2
exit 1
