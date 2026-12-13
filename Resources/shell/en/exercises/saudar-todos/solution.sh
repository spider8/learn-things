#!/bin/bash
if [ $# -eq 0 ]; then
  echo "usage: $0 name..." >&2
  exit 2
fi
printf 'Hello, %s!\n' "$@"
