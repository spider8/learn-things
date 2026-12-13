#!/bin/bash
if [ $# -eq 0 ]; then
  echo "uso: $0 título [item...]" >&2
  exit 2
fi
titulo=$1
shift
echo "$titulo ($#)"
printf '  - %s\n' "$@"
