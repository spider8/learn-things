#!/bin/bash
if [ -d trava ]; then
  echo "já está rodando" >&2
  exit 1
fi
mkdir trava
trap 'rmdir trava' EXIT
"$@"
