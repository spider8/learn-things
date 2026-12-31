#!/bin/bash
if [ -d lock ]; then
  echo "já está rodando" >&2
  exit 1
fi
mkdir lock
trap 'rmdir lock' EXIT
"$@"
