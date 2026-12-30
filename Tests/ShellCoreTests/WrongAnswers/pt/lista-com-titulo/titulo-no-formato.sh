#!/bin/bash
if [ $# -eq 0 ]; then
  echo "uso: $0 título [item...]" >&2
  exit 2
fi
titulo=$1
shift
printf "$titulo ($#)""\n"
if [ $# -gt 0 ]; then
  printf '  - %s\n' "$@"
fi
