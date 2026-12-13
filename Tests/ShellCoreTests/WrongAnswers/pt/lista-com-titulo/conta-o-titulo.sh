#!/bin/bash
if [ $# -eq 0 ]; then
  echo "uso: $0 título [item...]" >&2
  exit 2
fi
echo "$1 ($#)"
shift
if [ $# -gt 0 ]; then
  printf '  - %s\n' "$@"
fi
