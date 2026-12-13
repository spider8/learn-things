#!/bin/bash
if [ $# -eq 0 ]; then
  echo "uso: $0 nome..." >&2
  exit 2
fi
printf 'Olá, %s!\n' "$@"
