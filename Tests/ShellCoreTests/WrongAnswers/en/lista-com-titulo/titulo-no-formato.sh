#!/bin/bash
if [ $# -eq 0 ]; then
  echo "usage: $0 title [item...]" >&2
  exit 2
fi
title=$1
shift
printf "$title ($#)""\n"
if [ $# -gt 0 ]; then
  printf '  - %s\n' "$@"
fi
