#!/bin/bash
if ! mkdir trava 2> /dev/null; then
  echo "já está rodando" >&2
  exit 1
fi
trap 'rmdir trava' EXIT
"$@"
